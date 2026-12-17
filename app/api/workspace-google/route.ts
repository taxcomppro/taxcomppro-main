import {auth} from '@/lib/auth'

const admin='https://admin.taxcomppro.com/'
const callback='https://www.taxcomppro.com/api/workspace-google'
export const dynamic='force-dynamic'

function redirect(location:string, cookies:string[]=[]){
  const headers=new Headers({Location:location,'Cache-Control':'private, no-store','Referrer-Policy':'no-referrer'})
  for(const cookie of cookies)headers.append('Set-Cookie',cookie)
  return new Response(null,{status:303,headers})
}

export async function GET(request:Request){
  const url=new URL(request.url)
  if(!['https://www.taxcomppro.com','https://taxcomppro.com'].includes(url.origin))
    return new Response(null,{status:404})
  const result=url.searchParams.get('result')
  if(result)return redirect(admin+(result==='ok'?'?google=return':'?google=failed'))
  if(request.method!=='GET'||request.headers.get('sec-fetch-site')==='cross-site'||request.headers.has('next-router-prefetch')||request.headers.get('purpose')==='prefetch')
    return new Response(null,{status:403})
  try{
    const response=await auth.api.signInSocial({
      body:{provider:'google',callbackURL:callback+'?result=ok',errorCallbackURL:callback+'?result=failed',disableRedirect:true},
      asResponse:true
    })
    if(!response.ok)return redirect(admin+'?google=failed')
    const destination=new URL((await response.json()).url)
    if(destination.origin!=='https://accounts.google.com'||!destination.searchParams.has('state'))
      return redirect(admin+'?google=failed')
    destination.searchParams.set('prompt','select_account')
    return redirect(destination.href,response.headers.getSetCookie())
  }catch{return redirect(admin+'?google=failed')}
}
