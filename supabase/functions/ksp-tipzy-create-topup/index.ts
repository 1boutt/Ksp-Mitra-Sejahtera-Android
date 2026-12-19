import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";
const json=(body:unknown,status=200)=>new Response(JSON.stringify(body),{status,headers:{"Content-Type":"application/json","Cache-Control":"no-store"}});
const safe=(v:unknown,fallback:string,max=120)=>String(v??"").trim().replace(/[\r\n\t]/g," ").slice(0,max)||fallback;
Deno.serve(async(req:Request)=>{
 if(req.method!=="POST")return json({error:"Method not allowed"},405);
 let admin:any=null, inserted:any=null;
 try{
  const auth=req.headers.get("Authorization")??"",jwt=auth.toLowerCase().startsWith("bearer ")?auth.slice(7).trim():"";
  if(!jwt)return json({error:"Silakan login kembali."},401);
  const keys=Deno.env.get("SUPABASE_SECRET_KEYS"),serviceKey=keys?JSON.parse(keys).default:Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  const url=Deno.env.get("SUPABASE_URL"),apiKey=Deno.env.get("TIPZY_API_KEY");
  if(!url||!serviceKey||!apiKey)return json({error:"Konfigurasi Tipzy belum tersedia."},503);
  admin=createClient(url,serviceKey,{auth:{persistSession:false}});
  const {data:authData,error:authError}=await admin.auth.getUser(jwt);
  if(authError||!authData.user)return json({error:"Sesi login tidak valid."},401);
  const user=authData.user,input=await req.json(),amount=Number(input.amount),channel=String(input.payment_channel??"").trim().toUpperCase();
  if(!Number.isSafeInteger(amount)||amount<1000)return json({error:"Nominal minimal top up Rp1.000."},400);
  if(!channel)return json({error:"Pilih metode pembayaran Tipzy."},400);
  let selected:any=null,providerStatus="Tipzy belum merespons.";
  for(let attempt=0;attempt<3&&!selected;attempt++){
   try{
    const channelsRes=await fetch("https://api.tipzy.id/api/v1/gateway/payment-channels",{
     headers:{"Authorization":"Bearer "+apiKey,"User-Agent":"KspMitraSejahtera/1.0","Accept":"application/json"},
     signal:AbortSignal.timeout(15000)
    });
    const channelsBody=await channelsRes.json().catch(()=>({}));
    const countries=Array.isArray(channelsBody?.result?.countries)?channelsBody.result.countries:[];
    const id=countries.find((x:any)=>String(x.code??"").toUpperCase()==="ID");
    const available=Array.isArray(id?.channels)?id.channels:Array.isArray(channelsBody?.result?.channels)?channelsBody.result.channels:[];
    if(channelsRes.ok&&channelsBody?.success===true)selected=available.find((x:any)=>String(x.code??"").toUpperCase()===channel)??null;
    providerStatus="Tipzy HTTP "+channelsRes.status;
   }catch(e){providerStatus=e instanceof Error?e.message:"Koneksi Tipzy gagal";}
   if(!selected&&attempt<2)await new Promise(resolve=>setTimeout(resolve,500*(attempt+1)));
  }
  if(!selected){
   const {data:previous,error:historyError}=await admin.from("member_wallet_topup_transactions")
    .select("payment_channel,payment_instructions").eq("status","paid").eq("payment_channel",channel)
    .order("created_at",{ascending:false}).limit(1).maybeSingle();
   if(!historyError&&previous){
    const instructions=previous.payment_instructions&&typeof previous.payment_instructions==="object"?previous.payment_instructions:{};
    selected={code:channel,label:instructions.payment_channel_label??channel,requires_phone:instructions.requires_phone===true,payment_category:instructions.payment_category??null,presentation:instructions.presentation??null};
    console.warn("Tipzy channel list unavailable; using previously successful channel",JSON.stringify({channel,providerStatus}));
   }
  }
  if(!selected)return json({error:"Metode pembayaran Tipzy sedang terganggu dan belum ada kanal pembayaran yang dapat dipakai. Silakan coba kembali."},503);
  const {data:profile}=await admin.from("profiles").select("full_name,phone").eq("id",user.id).maybeSingle();
  const phone=safe(input.phone,String(profile?.phone??""),30);
  if(selected.requires_phone===true&&!phone)return json({error:"Nomor HP wajib diisi untuk metode ini."},400);
  // Each top-up request creates a separate transaction, even if earlier payments remain pending.
  const {data:created,error:insertError}=await admin.from("member_wallet_topup_transactions").insert({customer_id:user.id,payment_channel:channel,amount,status:"creating"}).select("*").single();
  if(insertError||!created)return json({error:"Transaksi top up belum dapat disiapkan."},500);
  inserted=created;
  // Tipzy's payer email is set to the registered Admin mailbox so provider emails do not go to members.
  const payload:Record<string,unknown>={name:safe(profile?.full_name??user.email?.split("@")[0],"Anggota Ksp Mitra Sejahtera"),email:"ahmad.03101990@gmail.com",amount,payment_channel:channel,payment_country:"ID",message:"Top Up Simpanan Ksp Mitra Sejahtera - "+created.transaction_number,notify_overlay:false};
  if(selected.requires_phone===true)payload.phone=phone;
  const response=await fetch("https://api.tipzy.id/api/v1/gateway/transactions",{method:"POST",headers:{"Authorization":"Bearer "+apiKey,"User-Agent":"KspMitraSejahtera/1.0","Content-Type":"application/json"},body:JSON.stringify(payload),signal:AbortSignal.timeout(20000)});
  const raw=await response.text();
  let body:any={};
  try{body=raw?JSON.parse(raw):{};}catch{body={message:raw.slice(0,250)};}
  const result=body?.result??body?.data??{};
  const providerId=String(result.transaction_id??result.id??"").trim();
  const paymentUrl=String(result.payment_url??result.payment_checkout_url??result.ewallet_redirect_url??"").trim();
  const accepted=body?.success===true||result?.success===true;
  if(!response.ok||!accepted||!providerId||!paymentUrl.startsWith("https://")){
   const reason=safe(result?.message??result?.error??body?.message??body?.error??("Tipzy HTTP "+response.status),"Tipzy gagal membuat transaksi.",250);
   console.error("Tipzy gateway create rejected",JSON.stringify({http_status:response.status,content_type:response.headers.get("content-type"),provider_response:body}).slice(0,1200));
   await admin.from("member_wallet_topup_transactions").update({status:"failed",failure_reason:reason,updated_at:new Date().toISOString()}).eq("id",created.id);
   return json({error:"Tipzy gagal membuat pembayaran: "+reason},502);
  }
  const expires=result.payment_expires_at?new Date(result.payment_expires_at).toISOString():null;
  const {data:updated,error:updateError}=await admin.from("member_wallet_topup_transactions").update({
   tipzy_transaction_id:providerId,status:String(result.status??"pending").toLowerCase()==="pending"?"pending":"creating",
   payment_url:paymentUrl,payment_checkout_url:result.payment_checkout_url??result.ewallet_redirect_url??null,
   qr_string:result.qr_string??null,virtual_account_number:result.virtual_account_number??null,payment_code:result.payment_code??null,
   expires_at:expires,payment_instructions:{payment_channel_label:result.payment_channel_label??selected.label??channel,payment_category:result.payment_category??selected.payment_category??null,instrument_type:result.instrument_type??null,presentation:result.presentation??selected.presentation??null,qr_url:result.qr_url??null,status_page_url:result.status_page_url??null,payment_total_idr:result.payment_total_idr??amount,payment_fee_idr:result.payment_fee_idr??0,requires_phone:selected.requires_phone===true},
   updated_at:new Date().toISOString()
  }).eq("id",created.id).select("*").single();
  if(updateError||!updated)return json({error:"Pembayaran sudah dibuat tetapi data transaksi gagal disimpan. Hubungi Admin sebelum mencoba ulang."},500);
  return json({transaction:updated,reused:false});
 }catch(e){
  if(admin&&inserted)await admin.from("member_wallet_topup_transactions").update({status:"failed",failure_reason:"Gagal menyiapkan transaksi.",updated_at:new Date().toISOString()}).eq("id",inserted.id);
  console.error("ksp-tipzy-create-topup",e instanceof Error?e.message:"unknown");
  return json({error:"Pembayaran belum dapat dibuat. Periksa koneksi lalu coba kembali."},500);
 }
});