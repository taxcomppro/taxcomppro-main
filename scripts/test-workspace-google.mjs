import {betterAuth} from 'better-auth'
import {memoryAdapter} from 'better-auth/adapters/memory'
import {randomBytes} from 'node:crypto'
import ts from 'typescript'
import {readFileSync} from 'node:fs'
import assert from 'node:assert/strict'
const baseURL='https://www.taxcomppro.com'
const auth=betterAuth({baseURL,secret:randomBytes(40).toString('hex'),
  database:memoryAdapter({user:[],session:[],account:[],verification:[]}),
  advanced:{crossSubDomainCookies:{enabled:true,domain:'.taxcomppro.com'}},
  socialProviders:{google:{clientId:'synthetic',clientSecret:'synthetic'}}})
const source=readFileSync(new URL('../app/api/workspace-google/route.ts',import.meta.url),'utf8')
const code=ts.transpileModule(source,{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2022}}).outputText
const route={}
new Function('exports','require',code)(route,name=>{assert.equal(name,'@/lib/auth');return {auth}})
const call=(suffix='',headers={})=>route.GET(new Request(baseURL+'/api/workspace-google'+suffix,{headers}))
const start=await call('?next=https://other.invalid')
const provider=new URL(start.headers.get('location'))
assert.equal(provider.origin,'https://accounts.google.com')
assert.equal(provider.searchParams.get('prompt'),'select_account')
assert.equal(provider.searchParams.get('redirect_uri'),baseURL+'/api/auth/callback/google')
assert.ok(start.headers.getSetCookie().some(c=>c.includes('HttpOnly')&&c.includes('Secure')))
assert.equal((await call('?result=ok&next=https://other.invalid')).headers.get('location'),'https://admin.taxcomppro.com/?google=return')
assert.equal((await call('?result=failed')).headers.get('location'),'https://admin.taxcomppro.com/?google=failed')
assert.equal((await call('',{'sec-fetch-site':'cross-site'})).status,403)
console.log('PASS Google provider, OAuth state, fixed callback, errors and origin guard')
