import type { Request } from 'express'
import type { Profile } from 'passport-google-oauth20'
import { prisma } from '../lib/prisma.js'
import { createVerifyService } from './twilio.js'
import { desktopPathFromState } from './desktop-sign-in.js'
import type { User } from '../generated/prisma/index.js'

export type GoogleSignInResult = { user: User } | { user: false; message: string }

/**
 * The Google strategy's verify step. A desktop sign-in (D7) only finds an existing account by `googleId`; every other state
 * finds or creates the user with its organisation and provisions its Twilio Verify service.
 */
export async function verifyGoogleSignIn(req: Pick<Request, 'query'>, profile: Profile): Promise<GoogleSignInResult> {
  const email = profile.emails?.[0]?.value || ''
  const picture = profile.photos?.[0]?.value || ''
  const name = profile.displayName || ''

  if (!email) throw new Error('No email found in Google profile')

  const desktop = desktopPathFromState(req.query.state) !== null
  let user = await prisma.user.findUnique({ where: { googleId: profile.id } })

  if (!user) {
    if (desktop) return { user: false, message: 'No MakeReady account' }

    // Create new user with organization in a transaction
    const result = await prisma.$transaction(async (tx) => {
      const newUser = await tx.user.create({
        data: { googleId: profile.id, email, name, picture },
      })

      const organization = await tx.organization.create({
        data: {
          name: newUser.name, // Default organization name to user's name
          ownerId: newUser.id,
          isActive: true,
        },
      })

      const updatedUser = await tx.user.update({
        where: { id: newUser.id },
        data: { organizationId: organization.id },
      })

      return { user: updatedUser, organization }
    })

    user = result.user
    console.log('✅ New user created:', user.email)
    console.log('✅ Organization created:', result.organization.name)

    // Provision Twilio Verify service for the organization (async, non-blocking)
    createVerifyService(result.organization.name)
      .then(async (verifyResult) => {
        if (verifyResult.success && verifyResult.serviceSid) {
          await prisma.organization.update({
            where: { id: result.organization.id },
            data: { twilioVerifyServiceSid: verifyResult.serviceSid },
          })
          console.log('✅ Twilio Verify service provisioned for:', result.organization.name)
        } else {
          console.error('❌ Failed to provision Twilio Verify service:', verifyResult.error)
        }
      })
      .catch((error) => {
        console.error('❌ Error provisioning Twilio Verify service:', error)
      })
  } else {
    user = await prisma.user.update({
      where: { id: user.id },
      data: { email, name, picture },
    })
    console.log('✅ User updated:', user.email)
  }

  if (!user.isActive) {
    console.log('❌ Inactive user denied Google login:', user.email)
    return { user: false, message: 'User account is inactive' }
  }

  return { user }
}
