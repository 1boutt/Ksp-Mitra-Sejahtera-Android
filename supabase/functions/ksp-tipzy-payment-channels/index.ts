import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";
const json=(body:unknown,status=200)=>new Response(JSON.stringify(body),{status,headers:{"Content-Type":"application/json","Cache-Control":"no-store"}});
const wait=(ms:number)=>new Promise(resolve=>setTimeout(resolve,ms));
function extractChannels(body:any){
  const result=body?.result??body?.data??{};
  if(Array.isArray(result?.channels))return result.channels;
  const countries=Array.isArray(result?.countries)?result.countries:[];
  const indonesia=countries.find((x:any)=>String(x?.code??"").toUpperCase()==="ID");
  if(Array.isArray(indonesia?.channels))return indonesia.channels;
  if(Array.isArray(body?.channels))return body.channels;
  return [];
}
Deno.serve(async(req:Request)=>{
 if(req.method!=="POST")return json({error:"Method not allowed"},405);
 try{
  const auth=req.headers.get("Authorization")??"",jwt=auth.toLowerCase().startsWith("bearer ")?auth.slice(7).trim():"";
  if(!jwt)return json({error:"Silakan login kembali."},401);
  const keys=Deno.env.get("SUPABASE_SECRET_KEYS"),serviceKey=keys?JSON.parse(keys).default:Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  const url=Deno.env.get("SUPABASE_URL"),apiKey=Deno.env.get("TIPZY_API_KEY");
  if(!url||!serviceKey||!apiKey)return json({error:"Konfigurasi Tipzy belum tersedia."},503);
  const admin=createClient(url,serviceKey,{auth:{persistSession:false}});
  const {data,error}=await admin.auth.getUser(jwt);
  if(error||!data.user)return json({error:"Sesi login tidak valid."},401);

  let providerError="Tipzy belum merespons.";
  for(let attempt=0;attempt<3;attempt++){
   try{
    const response=await fetch("https://api.tipzy.id/api/v1/gateway/payment-channels",{
     headers:{"Authorization":"Bearer "+apiKey,"User-Agent":"KspMitraSejahtera/1.0","Accept":"application/json"},
     signal:AbortSignal.timeout(15000)
    });
    const raw=await response.text();
    let body:any={};try{body=raw?JSON.parse(raw):{};}catch{body={message:raw.slice(0,300)};}
    const channels=extractChannels(body);
    if(response.ok&&(body?.success===true||body?.result?.success===true)&&channels.length){
     const normalized=channels.filter((c:any)=>c?.code).map((c:any)=>({
      code:String(c.code),label:String(c.label??c.name??c.code),
      payment_category:c.payment_category??null,presentation:c.presentation??null,
      requires_phone:c.requires_phone===true
     }));
     if(normalized.length)return json({available:true,source:"tipzy",channels:normalized});
    }
    providerError="Tipzy HTTP "+response.status+": "+String(body?.message??body?.error??"Daftar kanal belum tersedia").slice(0,180);
    console.error("Tipzy payment channels rejected",JSON.stringify({attempt:attempt+1,http_status:response.status,provider_message:providerError}));
   }catch(e){
    providerError=e instanceof Error?e.message:"Koneksi Tipzy gagal";
    console.error("Tipzy payment channels request failed",JSON.stringify({attempt:attempt+1,message:providerError}));
   }
   if(attempt<2)await wait(500*(attempt+1));
  }

  // Use only channels that have already completed successfully for this merchant.
  const {data:previous,error:historyError}=await admin.from("member_wallet_topup_transactions")
   .select("payment_channel,payment_instructions").eq("status","paid")
   .order("created_at",{ascending:false}).limit(30);
  if(!historyError&&Array.isArray(previous)){
   const seen=new Set<string>(),fallback:any[]=[];
   for(const row of previous){
    const code=String(row.payment_channel??"").trim().toUpperCase();
    if(!code||seen.has(code))continue;
    seen.add(code);
    const instructions=row.payment_instructions&&typeof row.payment_instructions==="object"?row.payment_instructions:{};
    fallback.push({code,label:String(instructions.payment_channel_label??code),payment_category:instructions.payment_category??null,presentation:instructions.presentation??null,requires_phone:instructions.requires_phone===true});
   }
   if(fallback.length)return json({available:true,source:"last_successful_payment",warning:"Daftar Tipzy sedang mengalami gangguan. Menampilkan kanal yang pernah berhasil digunakan.",channels:fallback});
  }
  return json({available:false,error:"Metode pembayaran Tipzy sedang mengalami gangguan. Silakan coba kembali beberapa saat lagi.",provider_status:providerError},503);
 }catch(e){
  console.error("ksp-tipzy-payment-channels",e instanceof Error?e.message:"unknown");
  return json({error:"Tidak dapat memuat metode pembayaran. Silakan coba kembali."},500);
 }
});