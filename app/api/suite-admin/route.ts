import { timingSafeEqual } from 'node:crypto'
import { auth } from '@/lib/auth'
import { prisma } from '@/lib/prisma'

export async function POST(request: Request) {
  const secret = process.env.SUITE_ADMIN_SECRET
  if (process.env.SUITE_ADMIN !== '1' || !secret || secret.length < 43)
    return new Response(null, { status:404 })
  const expected = Buffer.from('Bearer ' + secret)
  const actual = Buffer.from(request.headers.get('authorization') || '')
  if (actual.length !== expected.length || !timingSafeEqual(actual, expected))
    return new Response(null, { status:403 })
  const session = await auth.api.getSession({ headers:request.headers })
  if (!session) return new Response(null, { status:401 })
  const data = await request.json().catch(() => null)
  if (!data || (data.revoke !== null && (typeof data.revoke !== 'string' || !/^[A-Za-z0-9_-]{1,128}$/.test(data.revoke))))
    return new Response(null, { status:400 })
  const [row] = await prisma.$queryRaw<{result:unknown}[]>
    `SELECT suite.admin(${session.user.id}, ${session.session.id}, ${data.revoke}::text) AS result`
  if (!row?.result) return new Response(null, { status:403 })
  return Response.json(row.result, { headers:{'Cache-Control':'private, no-store'} })
}
