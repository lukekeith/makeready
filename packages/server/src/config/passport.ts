import passport from 'passport'
import { Strategy as GoogleStrategy } from 'passport-google-oauth20'
import { prisma } from '../lib/prisma.js'
import { verifyGoogleSignIn } from '../services/google-sign-in.js'
import type { User } from '../generated/prisma/index.js'

passport.use(
  new GoogleStrategy(
    {
      clientID: process.env.GOOGLE_CLIENT_ID!,
      clientSecret: process.env.GOOGLE_CLIENT_SECRET!,
      callbackURL: process.env.GOOGLE_CALLBACK_URL!,
      passReqToCallback: true,
    },
    async (req, _accessToken, _refreshToken, profile, done) => {
      try {
        const result = await verifyGoogleSignIn(req, profile)
        if (result.user === false) return done(null, false, { message: result.message })
        return done(null, result.user)
      } catch (error) {
        console.error('❌ Passport error:', error)
        return done(error as Error)
      }
    }
  )
)

// Session data structure for caching user
interface SessionData {
  id: string
  data: User
  fetchedAt: number
}

// How long before we refresh user data from DB (5 minutes)
const SESSION_STALE_THRESHOLD = 5 * 60 * 1000

// Serialize user to session - store full user data to avoid DB lookups
passport.serializeUser((user: any, done) => {
  const sessionData: SessionData = {
    id: user.id,
    data: user,
    fetchedAt: Date.now(),
  }
  done(null, sessionData)
})

// Deserialize user from session - use cached data when fresh
passport.deserializeUser(async (session: SessionData | string, done) => {
  try {
    // Handle legacy sessions that only stored user ID as string
    if (typeof session === 'string') {
      const user = await prisma.user.findUnique({ where: { id: session } })
      if (user) {
        if (!user.isActive) {
          done(new Error('User account is inactive'))
          return
        }
        done(null, user)
      } else {
        done(new Error('User not found'))
      }
      return
    }

    // Check if cached data is still fresh
    const isFresh = session.fetchedAt && Date.now() - session.fetchedAt < SESSION_STALE_THRESHOLD
    if (isFresh && session.data) {
      if (session.data.isActive === false) {
        done(new Error('User account is inactive'))
        return
      }
      // Use cached data - no DB query needed
      done(null, session.data)
      return
    }

    // Data is stale, refresh from database
    const user = await prisma.user.findUnique({
      where: { id: session.id },
    })
    if (user) {
      if (!user.isActive) {
        done(new Error('User account is inactive'))
        return
      }
      done(null, user)
    } else {
      done(new Error('User not found'))
    }
  } catch (error) {
    done(error as Error)
  }
})

export { passport }
export type { User }
