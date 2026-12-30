import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";
const out=(x:unknown,s=200)=>new Response(JSON.stringify(x),{status:s,headers:{"Content-Type":"application/json","Cache-Control":"no-store"}});
function svc(){const d=Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")||Deno.env.get("SUPABASE_SECRET_KEY");if(d)return d;try{const p=JSON.parse(Deno.env.get("SUPABASE_SECRET_KEYS")||"{}");return p.default||p.service_role||p.serviceRole||"";}catch(_){return "";}}
function randomCode(n=7){const alphabet='ABCDEFGHJKLMNPQRSTUVWXYZ23456789',bytes=new Uint8Array(n);crypto.getRandomValues(bytes);return Array.from(bytes,b=>alphabet[b%alphabet.length]).join('');}
async function mac(method:string,path:string,stamp:string,body:string){const k=await crypto.subtle.importKey("raw",new TextEncoder().encode(Deno.env.get("MITEPAY_PRIVATE_KEY")||""),{name:"HMAC",hash:"SHA-256"},false,["sign"]);const v=[method,path,"",stamp,body].join("\n");const s=await crypto.subtle.sign("HMAC",k,new TextEncoder().encode(v));return [...new Uint8Array(s)].map(b=>b.toString(16).padStart(2,"0")).join("");}
Deno.serve(async(req)=>{
 if(req.method!=="POST")return out({error:"Method not allowed"},405);
 const h=req.headers.get("Authorization")||"",jwt=h.toLowerCase().startsWith("bearer ")?h.slice(7).trim():"";
 if(!jwt)return out({error:"Silakan login kembali."},401);
 const url=Deno.env.get("SUPABASE_URL")||"",key=svc(),api=Deno.env.get("MITEPAY_API_KEY")||"";
 if(!url||!key||!api||!Deno.env.get("MITEPAY_PRIVATE_KEY"))return out({error:"Konfigurasi Mitepay belum lengkap."},503);
 const db=createClient(url,key,{auth:{persistSession:false}}),auth=await db.auth.getUser(jwt);
 if(auth.error||!auth.data.user)return out({error:"Sesi login tidak valid."},401);
 const user=auth.data.user,input=await req.json(),kind=String(input.kind||""),slug=String(input.payment_method||"");
 if(!["wallet_topup","credit","ewallet","cash_purchase"].includes(kind)||!slug)return out({error:"Data pembayaran tidak valid."},400);
 const prof=await db.from("profiles").select("full_name,phone").eq("id",user.id).maybeSingle();
 let table="",row:any=null,amount=Number(input.amount),type=String(input.transaction_type||"down_payment"),appId=input.application_id||null,instId=input.installment_id||null,subId=null,itemName="";
 if(kind==="wallet_topup"){
  if(!Number.isSafeInteger(amount)||amount<1000)return out({error:"Nominal minimal Rp1.000."},400);
  table="member_wallet_topup_transactions";itemName="Isi Saldo Simpanan KSP";
  const r=await db.from(table).insert({customer_id:user.id,payment_channel:slug,amount,status:"creating"}).select("*").single();if(r.error)return out({error:"Transaksi top up gagal disiapkan."},500);row=r.data;
 }else if(kind==="ewallet"){
  const provider=String(input.provider||""),dest=String(input.destination_number||"").replace(/\D/g,"");
  if(!["DANA","OVO","GoPay","ShopeePay","LinkAja"].includes(provider)||dest.length<9||dest.length>15||![20000,50000,100000,200000,300000,500000,750000].includes(amount))return out({error:"Data E-Wallet tidak valid."},400);
  table="ewallet_topup_orders";itemName="Top Up E-Wallet "+provider;
  const r=await db.from(table).insert({customer_id:user.id,provider,destination_number:dest,amount,payment_channel:slug,status:"creating"}).select("*").single();if(r.error)return out({error:"Pesanan E-Wallet gagal disiapkan."},500);row=r.data;
  const numbered=await db.from(table).update({transaction_number:randomCode(7),updated_at:new Date().toISOString()}).eq("id",row.id).select("*").single();if(numbered.error)return out({error:"Nomor transaksi E-Wallet gagal dibuat."},500);row=numbered.data;
 }else if(kind==="cash_purchase"){
  const orderId=String(input.cash_order_id||"");
  const o=await db.from("cash_purchase_orders").select("id,customer_id,unit_price,purchase_type,down_payment_amount,payment_status,paylater_limit_released,order_number,product_brand,product_model").eq("id",orderId).eq("customer_id",user.id).maybeSingle();
  if(o.error||!o.data)return out({error:"Pesanan pembelian tidak ditemukan."},404);
  if(o.data.payment_status!=="unpaid")return out({error:"Pesanan ini sudah memiliki status pembayaran."},409);
  if(o.data.purchase_type==="paylater"&&o.data.paylater_limit_released===true)return out({error:"Pesanan PayLater sudah dibatalkan."},409);
  amount=Math.round(Number(o.data.purchase_type==="paylater"?o.data.down_payment_amount:o.data.unit_price));
  if(!Number.isSafeInteger(amount)||amount<1000)return out({error:"Nominal pembayaran pesanan tidak valid."},400);
  table="cash_purchase_payment_transactions";itemName="Pembayaran Pesanan "+String(o.data.product_brand||"")+" "+String(o.data.product_model||"");
  const active=await db.from(table).select("id").eq("cash_order_id",orderId).in("status",["creating","pending"]).limit(1);if(active.data?.length)return out({error:"Pembayaran pesanan ini masih berlangsung."},409);
  const r=await db.from(table).insert({cash_order_id:orderId,customer_id:user.id,payment_channel:"Mitepay • "+slug,amount,status:"creating"}).select("*").single();if(r.error)return out({error:"Transaksi pembelian gagal disiapkan."},500);row=r.data;
 }else{
  if(!["down_payment","installment"].includes(type))return out({error:"Jenis cicilan tidak valid."},400);
  if(type==="down_payment"){
   const a=await db.from("credit_applications").select("id,status").eq("id",appId).eq("customer_id",user.id).maybeSingle();if(!a.data||a.data.status!=="approved")return out({error:"Pengajuan belum disetujui."},409);
   const c=await db.from("credit_contracts").select("down_payment,contract_status").eq("application_id",appId).eq("customer_id",user.id).order("approved_at",{ascending:false}).limit(1).maybeSingle();if(!c.data||!["signed","legacy"].includes(c.data.contract_status))return out({error:"Kontrak belum disetujui."},409);
   amount=Math.round(Number(c.data.down_payment));
   const active=await db.from("tipzy_payment_transactions").select("id").eq("application_id",appId).eq("customer_id",user.id).eq("transaction_type","down_payment").in("status",["creating","pending"]).limit(1);if(active.data?.length)return out({error:"Pembayaran uang muka sebelumnya masih berlangsung. Selesaikan transaksi tersebut terlebih dahulu."},409);
   const paid=await db.from("down_payment_submissions").select("id").eq("application_id",appId).eq("customer_id",user.id).eq("status","verified").limit(1);if(paid.data?.length)return out({error:"Uang muka sudah dibayar."},409);
   const s=await db.from("down_payment_submissions").insert({application_id:appId,customer_id:user.id,payment_method:"Mitepay • "+slug,status:"pending_review"}).select("id").single();if(s.error)return out({error:"Data uang muka gagal disiapkan."},500);subId=s.data.id;
   itemName="Pembayaran Uang Muka Cicilan";
  }else{
   const i=await db.from("installments").select("amount_due,amount_paid,contract_id").eq("id",instId).maybeSingle();if(!i.data)return out({error:"Angsuran tidak ditemukan."},404);
   const c=await db.from("credit_contracts").select("customer_id,application_id").eq("id",i.data.contract_id).maybeSingle();if(!c.data||c.data.customer_id!==user.id)return out({error:"Angsuran bukan milik Anda."},403);
   appId=c.data.application_id;amount=Math.round(Number(i.data.amount_due)-Number(i.data.amount_paid));if(amount<=0)return out({error:"Angsuran sudah lunas."},409);
   const active=await db.from("tipzy_payment_transactions").select("id").eq("installment_id",instId).eq("customer_id",user.id).in("status",["creating","pending"]).limit(1);if(active.data?.length)return out({error:"Pembayaran angsuran sebelumnya masih berlangsung."},409);
   itemName="Pembayaran Angsuran KSP";
  }
  table="tipzy_payment_transactions";
  const r=await db.from(table).insert({customer_id:user.id,application_id:appId,transaction_type:type,down_payment_submission_id:subId,installment_id:instId,payment_channel:slug,amount,status:"creating"}).select("*").single();if(r.error)return out({error:"Transaksi cicilan gagal disiapkan."},500);row=r.data;
 }
 const merchantRef="KSP-"+kind.toUpperCase()+"-"+String(row.id).replace(/-/g,""),body=JSON.stringify({merchant_reference:merchantRef,payment_method:slug,amount,customer:{name:prof.data?.full_name||"Anggota KSP",email:user.email||"member@kspmitra.id",phone:String(input.phone|| (kind==="ewallet"?input.destination_number:prof.data?.phone) || "")},items:[{name:itemName,unit_price:amount,quantity:1,subtotal:amount}],description:"Transaksi No "+randomCode(7),expiry_seconds:3600});
 const path="/v1/pg/transactions",stamp=new Date().toISOString(),signature=await mac("POST",path,stamp,body);
 try{
  const res=await fetch("https://api.mitepay.id"+path,{method:"POST",headers:{"Content-Type":"application/json","X-API-Key":api,"X-Timestamp":stamp,"X-Signature":signature},body,signal:AbortSignal.timeout(20000)}),raw=await res.text(),v=raw?JSON.parse(raw):{},d=v.data||{};
  if(!res.ok||v.success!==true||!d.reference||!String(d.checkout_url||"").startsWith("https://"))throw new Error(String(v.message||"Mitepay gagal membuat transaksi."));
  const actions=Array.isArray(d.payment?.actions)?d.payment.actions:[],find=(s:string)=>actions.find((x:any)=>String(x.descriptor||"").toUpperCase().includes(s))?.value||null;
  const instructions={provider:"mitepay",payment_channel_label:d.payment_method_name||slug,payment_total_idr:Number(d.total_amount||amount),payment_fee_idr:Number(d.total_fee||0),provider_payment_status:"pending"};
  const upd:any={mitepay_reference:d.reference,mitepay_merchant_reference:merchantRef,status:"pending",payment_url:d.checkout_url,payment_checkout_url:d.checkout_url,qr_string:find("QR_STRING"),virtual_account_number:find("VA_NUMBER"),payment_code:find("PAYMENT_CODE"),expires_at:d.expired_at||null,payment_instructions:instructions,updated_at:new Date().toISOString()};
  if(kind==="ewallet"){upd.payment_fee_idr=Number(d.total_fee||0);upd.payment_total_idr=Number(d.total_amount||amount);}
  const saved=await db.from(table).update(upd).eq("id",row.id).select("*").single();if(saved.error)return out({error:"Pembayaran dibuat tetapi detail belum tersimpan. Hubungi Admin."},500);
  return out({provider:"mitepay",transaction:saved.data});
 }catch(e){
  await db.from(table).update({status:"failed",failure_reason:"Mitepay gagal membuat transaksi.",updated_at:new Date().toISOString()}).eq("id",row.id);
  if(subId)await db.from("down_payment_submissions").update({status:"rejected"}).eq("id",subId);
  console.error("Mitepay create",e instanceof Error?e.message:"unknown");return out({error:"Mitepay belum berhasil membuat pembayaran."},502);
 }
});