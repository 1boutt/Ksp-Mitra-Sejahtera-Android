import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";
const reply=(v:unknown,s=200)=>new Response(JSON.stringify(v),{status:s,headers:{"Content-Type":"application/json","Cache-Control":"no-store"}});
async function hmac(v:string,k:string){const key=await crypto.subtle.importKey("raw",new TextEncoder().encode(k),{name:"HMAC",hash:"SHA-256"},false,["sign"]);const sig=await crypto.subtle.sign("HMAC",key,new TextEncoder().encode(v));return [...new Uint8Array(sig)].map(x=>x.toString(16).padStart(2,"0")).join("");}
function svc(){return Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")||Deno.env.get("SUPABASE_SECRET_KEY")||"";}
Deno.serve(async(req)=>{
 if(req.method!=="POST")return reply({error:"Method not allowed"},405);
 const auth=req.headers.get("Authorization")||"",jwt=auth.toLowerCase().startsWith("bearer ")?auth.slice(7):"";
 if(!jwt)return reply({error:"Silakan login kembali."},401);
 const url=Deno.env.get("SUPABASE_URL")||"",service=svc(),api=Deno.env.get("MITEPAY_API_KEY")||"",privateKey=Deno.env.get("MITEPAY_PRIVATE_KEY")||"";
 if(!url||!service||!api||!privateKey)return reply({error:"Konfigurasi Mitepay belum lengkap."},503);
 const db=createClient(url,service,{auth:{persistSession:false}});
 const {data:user,error}=await db.auth.getUser(jwt);if(error||!user.user)return reply({error:"Sesi login tidak valid."},401);
 const path="/v1/pg/payment-methods",stamp=new Date().toISOString(),sig=await hmac(["GET",path,"",stamp,""].join("\n"),privateKey);
 try{
  const res=await fetch("https://api.mitepay.id"+path,{headers:{"X-API-Key":api,"X-Timestamp":stamp,"X-Signature":sig,"Accept":"application/json"},signal:AbortSignal.timeout(15000)});
  const body=await res.json().catch(()=>({})),data=body?.data??[];
  if(!res.ok||body?.success!==true)return reply({error:"Metode pembayaran Mitepay belum dapat dimuat."},502);
  const rows=Array.isArray(data)?data:Array.isArray(data?.payment_methods)?data.payment_methods:Array.isArray(data?.methods)?data.methods:[];
  const channels=rows.map((x:any)=>({code:String(x.slug??x.code??""),label:String(x.name??x.label??x.slug??"Metode pembayaran"),logo_url:x.logo_url??x.icon_url??null,requires_phone:x.requires_phone===true||x.phone_required===true||x.requires_customer_phone===true,fee:x.fee??x.total_fee??null})).filter((x:any)=>x.code);
  return reply({provider:"mitepay",available:channels.length>0,channels,payment_methods:rows});
 }catch(e){console.error("Mitepay channel request",e instanceof Error?e.message:"unknown");return reply({error:"Koneksi Mitepay belum tersedia."},502);}
});