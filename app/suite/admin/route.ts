import { NextResponse } from 'next/server'
import { auth } from '@/lib/auth'

export async function GET(request: Request) {
  if (process.env.SUITE_ADMIN !== '1') return new Response(null, { status:404 })
  const session = await auth.api.getSession({headers: request.headers})
  if (session?.user.role !== 'ADMIN') return new Response(null,{ status:403 })
  return NextResponse.redirect('https://admin.taxcomppro.com/', {headers:{'Cache-Control':'no-store'}})
}
