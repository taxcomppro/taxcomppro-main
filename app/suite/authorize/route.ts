import { randomBytes, createHash } from 'node:crypto'
import { NextRequest, NextResponse } from 'next/server'
import { auth } from '@/lib/auth'
import { prisma } from '@/lib/prisma'
import { suiteOrigins } from '@/lib/suite-origins'

export async function GET(req: NextRequest) {
  const origins = suiteOrigins()
  if (!origins || req.nextUrl.origin !== origins.tax) return new Response(null, { status: 404 })
  const client = req.nextUrl.searchParams.get('client') ?? 'atlas'
  const target = client === 'atlas' ? origins.atlas :
    client === 'tools' ? process.env.SUITE_TOOLS_ORIGIN :
    client === 'books' ? process.env.SUITE_BOOKS_ORIGIN : undefined
  if (!target || !/^https:\/\/[a-z0-9.-]+$/.test(target) || target === origins.tax ||
      (client !== 'atlas' && target === origins.atlas) ||
      (client !== 'atlas' && process.env.SUITE_TOOLS_ORIGIN === process.env.SUITE_BOOKS_ORIGIN))
    return new Response(null, { status:400 })
  const challenge = req.nextUrl.searchParams.get('challenge')
  if (!challenge || !/^[a-f0-9]{64}$/.test(challenge)) return new Response(null, { status: 400 })
  const session = await auth.api.getSession({ headers: req.headers })
  if (!session) return new Response(null, { status: 401 })
  const code = randomBytes(32).toString('hex')
  const hash = createHash('sha256').update(client === 'atlas' ? code : client + ':' + code).digest('hex')
  const [result] = await prisma.$queryRaw<{ok:boolean}[]>
    `SELECT suite.issue(${session.user.id}, ${session.session.id}, ${hash}, ${challenge}) AS ok`
  const url = new URL('/api/suite/callback', target)
  if (result?.ok) url.searchParams.set('code', code)
  return NextResponse.redirect(url, { headers: { 'Cache-Control': 'no-store', 'Referrer-Policy': 'no-referrer' } })
}
