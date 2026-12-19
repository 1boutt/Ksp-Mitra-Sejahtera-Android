import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";
const json=(body:unknown,status=200)=>new Response(JSON.stringify(body),{status,headers:{"Content-Type":"application/json","Cache-Control":"no-store"}});
const safe=(v:unknown,fallback:string,max=120)=>String(v??"").trim().replace(/[\r\n\t]/g," ").slice(0,max)||fallback;
Deno.serve(async(req:Request)=>{
 if(req.method!=="POST")return json({error:"Method not allowed"},405);
 let admin:any=null,submissionId:string|null=null,transactionId:string|null=null;
 try{
  const auth=req.headers.get("Authorization")??"",jwt=auth.toLowerCase().startsWith("bearer ")?auth.slice(7).trim():"";
  if(!jwt)return json({error:"Silakan login kembali."},401);
  const keys=Deno.env.get("SUPABASE_SECRET_KEYS"),serviceKey=keys?JSON.parse(keys).default:Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  const url=Deno.env.get("SUPABASE_URL"),apiKey=Deno.env.get("TIPZY_API_KEY");
  if(!url||!serviceKey||!apiKey)return json({error:"Konfigurasi Tipzy belum tersedia."},503);
  admin=createClient(url,serviceKey,{auth:{persistSession:false}});
  const {data:authData,error:authError}=await admin.auth.getUser(jwt);
  if(authError||!authData.user)return json({error:"Sesi login tidak valid."},401);
  const user=authData.user,input=await req.json();
  const transactionType=String(input.transaction_type??"down_payment").trim();
  const channel=String(input.payment_channel??"").trim().toUpperCase();
  if(!channel)return json({error:"Pilih metode pembayaran Tipzy."},400);
  if(!["down_payment","installment"].includes(transactionType))return json({error:"Jenis pembayaran tidak valid."},400);

  const channelsRes=await fetch("https://api.tipzy.id/api/v1/gateway/payment-channels",{
   headers:{"Authorization":"Bearer "+apiKey,"User-Agent":"KspMitraSejahtera/1.0","Accept":"application/json"},
   signal:AbortSignal.timeout(15000)
  });
  const channelsRaw=await channelsRes.text();let channelsBody:any={};
  try{channelsBody=channelsRaw?JSON.parse(channelsRaw):{};}catch{channelsBody={};}
  const result=channelsBody?.result??channelsBody?.data??{};
  const country=Array.isArray(result?.countries)?result.countries.find((x:any)=>String(x?.code??"").toUpperCase()==="ID"):null;
  const available=Array.isArray(result?.channels)?result.channels:Array.isArray(country?.channels)?country.channels:[];
  if(!channelsRes.ok||channelsBody?.success!==true)return json({error:"Daftar metode pembayaran Tipzy belum tersedia. Silakan coba kembali."},503);
  const selected=available.find((x:any)=>String(x?.code??"").toUpperCase()===channel);
  if(!selected)return json({error:"Metode pembayaran tersebut sedang tidak tersedia."},400);

  let amount=0,applicationId:string|null=null,installmentId:string|null=null;
  if(transactionType==="down_payment"){
   applicationId=String(input.application_id??"").trim();
   if(!applicationId)return json({error:"Pengajuan cicilan tidak valid."},400);
   const {data:app,error:appError}=await admin.from("credit_applications").select("id,customer_id,status,order_number").eq("id",applicationId).eq("customer_id",user.id).maybeSingle();
   if(appError||!app)return json({error:"Pengajuan cicilan tidak ditemukan."},404);
   if(app.status!=="approved")return json({error:"Pengajuan belum disetujui Admin."},409);
   const {data:contract,error:contractError}=await admin.from("credit_contracts").select("id,down_payment,contract_status").eq("application_id",applicationId).eq("customer_id",user.id).order("approved_at",{ascending:false}).limit(1).maybeSingle();
   if(contractError||!contract)return json({error:"Kontrak cicilan belum tersedia."},409);
   if(!["signed","legacy"].includes(String(contract.contract_status)))return json({error:"Setujui kontrak cicilan terlebih dahulu."},409);
   amount=Math.round(Number(contract.down_payment));
   const {data:active}=await admin.from("tipzy_payment_transactions").select("id").eq("application_id",applicationId).eq("customer_id",user.id).eq("transaction_type","down_payment").in("status",["creating","pending"]).limit(1);
   if(active?.length)return json({error:"Pembayaran uang muka sebelumnya masih berlangsung. Buka transaksi tersebut terlebih dahulu."},409);
   const {data:paid}=await admin.from("down_payment_submissions").select("id").eq("application_id",applicationId).eq("customer_id",user.id).eq("status","verified").limit(1);
   if(paid?.length)return json({error:"Uang muka untuk pengajuan ini sudah dibayar."},409);
   const {data:submission,error:submissionError}=await admin.from("down_payment_submissions").insert({application_id:applicationId,customer_id:user.id,payment_method:"Tipzy • "+channel,status:"pending_review"}).select("id").single();
   if(submissionError||!submission)return json({error:"Data pembayaran uang muka belum dapat disiapkan."},500);
   submissionId=String(submission.id);
  }else{
   installmentId=String(input.installment_id??"").trim();
   if(!installmentId)return json({error:"Angsuran tidak valid."},400);
   const {data:installment,error:installmentError}=await admin.from("installments").select("id,amount_due,amount_paid,contract_id").eq("id",installmentId).maybeSingle();
   if(installmentError||!installment)return json({error:"Angsuran tidak ditemukan."},404);
   const {data:contract}=await admin.from("credit_contracts").select("customer_id,application_id").eq("id",installment.contract_id).maybeSingle();
   if(!contract||contract.customer_id!==user.id)return json({error:"Angsuran bukan milik akun ini."},403);
   applicationId=String(contract.application_id??"");
   if(!applicationId)return json({error:"Kontrak cicilan tidak terhubung dengan pengajuan."},409);
   amount=Math.round(Number(installment.amount_due)-Number(installment.amount_paid));
   if(amount<=0)return json({error:"Angsuran ini sudah lunas."},409);
  }
  if(!Number.isSafeInteger(amount)||amount<1000)return json({error:"Nominal pembayaran tidak valid."},400);

  const {data:profile}=await admin.from("profiles").select("full_name,phone").eq("id",user.id).maybeSingle();
  const phone=safe(input.phone,String(profile?.phone??""),30);
  if(selected.requires_phone===true&&!phone)return json({error:"Nomor HP wajib diisi untuk metode ini."},400);
  const {data:created,error:insertError}=await admin.from("tipzy_payment_transactions").insert({
   customer_id:user.id,application_id:applicationId,transaction_type:transactionType,
   down_payment_submission_id:submissionId,installment_id:installmentId,
   payment_channel:channel,amount,currency:"IDR",status:"creating"
  }).select("*").single();
  if(insertError||!created)return json({error:"Transaksi Tipzy belum dapat disiapkan."},500);
  transactionId=String(created.id);
  const payload:Record<string,unknown>={
   name:safe(profile?.full_name??user.email?.split("@")[0],"Anggota Ksp Mitra Sejahtera"),
   email:safe(user.email??"","member@kspmitra.id"),amount,payment_channel:channel,payment_country:"ID",
   message:(transactionType==="down_payment"?"Uang Muka":"Cicilan")+" Ksp Mitra Sejahtera - "+created.id,
   notify_overlay:false
  };
  if(selected.requires_phone===true)payload.phone=phone;
  const response=await fetch("https://api.tipzy.id/api/v1/gateway/transactions",{
   method:"POST",headers:{"Authorization":"Bearer "+apiKey,"User-Agent":"KspMitraSejahtera/1.0","Content-Type":"application/json","Accept":"application/json"},
   body:JSON.stringify(payload),signal:AbortSignal.timeout(20000)
  });
  const raw=await response.text();let body:any={};
  try{body=raw?JSON.parse(raw):{};}catch{body={message:raw.slice(0,250)};}
  const data=body?.result??body?.data??{};
  const providerId=String(data.transaction_id??data.id??"").trim();
  const paymentUrl=String(data.payment_url??data.payment_checkout_url??data.ewallet_redirect_url??"").trim();
  const accepted=body?.success===true||data?.success===true;
  if(!response.ok||!accepted||!providerId||!paymentUrl.startsWith("https://")){
   const reason=safe(data?.message??data?.error??body?.message??body?.error??("Tipzy HTTP "+response.status),"Tipzy gagal membuat transaksi.",220);
   await admin.from("tipzy_payment_transactions").update({status:"failed",failure_reason:reason,updated_at:new Date().toISOString()}).eq("id",created.id);
   if(submissionId)await admin.from("down_payment_submissions").update({status:"rejected"}).eq("id",submissionId);
   return json({error:"Tipzy gagal membuat pembayaran: "+reason},502);
  }
  const expires=data.payment_expires_at?new Date(data.payment_expires_at).toISOString():null;
  const {data:updated,error:updateError}=await admin.from("tipzy_payment_transactions").update({
   tipzy_transaction_id:providerId,status:String(data.status??"pending").toLowerCase()==="pending"?"pending":"creating",
   payment_url:paymentUrl,payment_checkout_url:data.payment_checkout_url??data.ewallet_redirect_url??null,
   qr_string:data.qr_string??null,virtual_account_number:data.virtual_account_number??null,payment_code:data.payment_code??null,
   expires_at:expires,payment_instructions:{
    payment_channel_label:data.payment_channel_label??selected.label??channel,
    payment_category:data.payment_category??selected.payment_category??null,
    instrument_type:data.instrument_type??null,presentation:data.presentation??selected.presentation??null,
    qr_url:data.qr_url??null,status_page_url:data.status_page_url??null,
    payment_total_idr:data.payment_total_idr??amount,payment_fee_idr:data.payment_fee_idr??0,
    requires_phone:selected.requires_phone===true
   },updated_at:new Date().toISOString()
  }).eq("id",created.id).select("*").single();
  if(updateError||!updated)return json({error:"Pembayaran dibuat tetapi data transaksi gagal disimpan. Hubungi Admin sebelum mencoba ulang."},500);
  return json({transaction:updated});
 }catch(e){
  if(admin&&transactionId)await admin.from("tipzy_payment_transactions").update({status:"failed",failure_reason:"Gagal menyiapkan transaksi.",updated_at:new Date().toISOString()}).eq("id",transactionId);
  if(admin&&submissionId)await admin.from("down_payment_submissions").update({status:"rejected"}).eq("id",submissionId);
  console.error("ksp-tipzy-create-credit-payment",e instanceof Error?e.message:"unknown");
  return json({error:"Pembayaran belum dapat dibuat. Periksa koneksi lalu coba kembali."},500);
 }
});