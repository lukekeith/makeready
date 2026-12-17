/**
 * desktop-preview D6: a malformed id (Prisma P2023 on a uuid column) is missing, like an unmanaged lesson.
 */
import { describe, expect, it } from 'vitest'
import { Prisma } from '../src/generated/prisma/index.js'
import { orMissing } from '../src/services/desktop-preview.service.js'

const prismaError = (code: string) => new Prisma.PrismaClientKnownRequestError('boom', { code, clientVersion: 'test' })

describe('orMissing', () => {
  it('answers null for P2023 (an id of the wrong shape)', async () => {
    expect(await orMissing(Promise.reject(prismaError('P2023')))).toBeNull()
  })
  it('passes a found row through', async () => {
    expect(await orMissing(Promise.resolve({ id: 'a' }))).toEqual({ id: 'a' })
  })
  it('rethrows any other error', async () => {
    await expect(orMissing(Promise.reject(prismaError('P2002')))).rejects.toThrow('boom')
  })
})
