import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";
const out=(x:unknown,s=200)=>new Response(JSON.stringify(x),{status:s,headers:{"Content-Type":"application/json","Cache-Control":"no-store"}});
function svc(){const d=Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")||Deno.env.get("SUPABASE_SECRET_KEY");if(d)return d;try{const p=JSON.parse(Deno.env.get("SUPABASE_SECRET_KEYS")||"{}");return p.default||p.service_role||p.serviceRole||"";}catch(_){return "";}}
function hex(v:string){if(!/^[0-9a-f]{64}$/i.test(v))return null;const b=new Uint8Array(32);for(let i=0;i<32;i++)b[i]=parseInt(v.slice(i*2,i*2+2),16);return b;}
async function verify(raw:string,sig:string,key:string){const b=hex(sig.trim().replace(/^sha256=/i,""));if(!b)return false;const k=await crypto.subtle.importKey("raw",new TextEncoder().encode(key),{name:"HMAC",hash:"SHA-256"},false,["verify"]);return crypto.subtle.verify("HMAC",k,b,new TextEncoder().encode(raw));}
Deno.serve(async(req)=>{
 if(req.method==="GET")return out({service:"KSP Mitepay Webhook",status:"ready"});
 if(req.method!=="POST")return out({error:"Method not allowed"},405);
 try{
  const raw=await req.text();if(!raw||raw.length>256000)return out({error:"Invalid body"},400);
  const key=Deno.env.get("MITEPAY_PRIVATE_KEY")||"",url=Deno.env.get("SUPABASE_URL")||"",service=svc();
  if(!key||!url||!service)return out({error:"Server configuration unavailable"},503);
  if(!await verify(raw,req.headers.get("X-Mitepay-Signature")||"",key))return out({error:"Invalid signature"},401);
  const body=JSON.parse(raw),event=String(req.headers.get("X-Mitepay-Event")||body.event||""),d=body.data||{},ref=String(d.reference||"").trim(),amount=Number(d.amount);
  const paidAt=Number.isNaN(Date.parse(d.paid_at||""))?new Date().toISOString():new Date(d.paid_at).toISOString();
  if(!ref)return out({error:"Missing transaction reference"},400);
  const db=createClient(url,service,{auth:{persistSession:false}});
  const failed=["transaction.failed","transaction.expired","transaction.cancelled"].includes(event),newStatus=event.endsWith("expired")?"expired":event.endsWith("cancelled")?"cancelled":"failed";
  const w=await db.from("member_wallet_topup_transactions").select("id,amount,currency,status").eq("mitepay_reference",ref).maybeSingle();
  if(w.error)return out({error:"Wallet lookup failed"},500);
  if(w.data){
   if(event==="transaction.paid"){
    if(w.data.status==="paid")return out({received:true,success:true,transaction_type:"wallet_topup",already_processed:true});
    if(!["creating","pending"].includes(String(w.data.status)))return out({error:"Wallet transaction is no longer payable"},409);
    if(w.data.currency!=="IDR"||Math.round(Number(w.data.amount)*100)!==Math.round(amount*100))return out({error:"Amount mismatch"},400);
    const done=await db.rpc("complete_member_wallet_topup",{p_transaction_id:w.data.id,p_paid_at:paidAt,p_paid_amount:amount});if(done.error)return out({error:"Wallet completion failed; retry callback"},500);
    await db.from("member_wallet_topup_transactions").update({last_webhook_at:new Date().toISOString(),last_webhook_payload:body}).eq("id",w.data.id);
   }else if(failed)await db.from("member_wallet_topup_transactions").update({status:newStatus,last_webhook_at:new Date().toISOString(),last_webhook_payload:body,updated_at:new Date().toISOString()}).eq("id",w.data.id).in("status",["creating","pending"]);
   return out({received:true,success:event==="transaction.paid",transaction_type:"wallet_topup"});
  }
  const c=await db.from("tipzy_payment_transactions").select("id,amount,currency,status,transaction_type,down_payment_submission_id").eq("mitepay_reference",ref).maybeSingle();
  if(c.error)return out({error:"Credit lookup failed"},500);
  if(c.data){
   if(event==="transaction.paid"){
    if(c.data.status==="paid")return out({received:true,success:true,transaction_type:c.data.transaction_type,already_processed:true});
    if(!["creating","pending"].includes(String(c.data.status)))return out({error:"Credit transaction is no longer payable"},409);
    if(c.data.currency!=="IDR"||Math.round(Number(c.data.amount)*100)!==Math.round(amount*100))return out({error:"Amount mismatch"},400);
    await db.from("tipzy_payment_transactions").update({status:"pending",last_webhook_at:new Date().toISOString(),last_webhook_payload:body}).eq("id",c.data.id).neq("status","paid");
    const done=await db.rpc("complete_tipzy_payment",{p_transaction_id:c.data.id,p_paid_at:paidAt,p_paid_amount:amount});if(done.error)return out({error:"Credit completion failed; retry callback"},500);
   }else if(failed){
    await db.from("tipzy_payment_transactions").update({status:newStatus,last_webhook_at:new Date().toISOString(),last_webhook_payload:body,updated_at:new Date().toISOString()}).eq("id",c.data.id).in("status",["creating","pending"]);
    if(c.data.down_payment_submission_id)await db.from("down_payment_submissions").update({status:"rejected"}).eq("id",c.data.down_payment_submission_id).in("status",["pending_review","pending"]);
   }
   return out({received:true,success:event==="transaction.paid",transaction_type:c.data.transaction_type});
  }
  const cp=await db.from("cash_purchase_payment_transactions").select("id,amount,currency,status,cash_order_id").eq("mitepay_reference",ref).maybeSingle();
  if(cp.error)return out({error:"Cash purchase lookup failed"},500);
  if(cp.data){
   if(event==="transaction.paid"){
    if(cp.data.status==="paid")return out({received:true,success:true,transaction_type:"cash_purchase",already_processed:true});
    if(!["creating","pending"].includes(String(cp.data.status)))return out({error:"Cash purchase transaction is no longer payable"},409);
    if(cp.data.currency!=="IDR"||Math.round(Number(cp.data.amount)*100)!==Math.round(amount*100))return out({error:"Amount mismatch"},400);
    const done=await db.rpc("complete_cash_purchase_tipzy_payment",{p_transaction_id:cp.data.id,p_paid_at:paidAt,p_paid_amount:amount});if(done.error)return out({error:"Order completion failed; retry callback"},500);
    await db.from("cash_purchase_payment_transactions").update({last_webhook_at:new Date().toISOString(),last_webhook_payload:body}).eq("id",cp.data.id);
   }else if(failed)await db.from("cash_purchase_payment_transactions").update({status:newStatus,last_webhook_at:new Date().toISOString(),last_webhook_payload:body,updated_at:new Date().toISOString()}).eq("id",cp.data.id).in("status",["creating","pending"]);
   return out({received:true,success:event==="transaction.paid",transaction_type:"cash_purchase"});
  }
  const e=await db.from("ewallet_topup_orders").select("id,amount,status,payment_instructions").eq("mitepay_reference",ref).maybeSingle();
  if(e.error)return out({error:"E-Wallet lookup failed"},500);if(!e.data)return out({error:"Transaction not found"},404);
  if(event==="transaction.paid"){
   if(["failed","expired","cancelled"].includes(String(e.data.status)))return out({error:"E-Wallet transaction is no longer payable"},409);
   if(Math.round(Number(e.data.amount)*100)!==Math.round(amount*100))return out({error:"Amount mismatch"},400);
   const instructions={...(e.data.payment_instructions||{}),provider:"mitepay",provider_payment_status:"paid",provider_paid_at:paidAt,provider_reference:ref};
   const upd=await db.from("ewallet_topup_orders").update({status:"pending",paid_at:paidAt,payment_instructions:instructions,updated_at:new Date().toISOString()}).eq("id",e.data.id).in("status",["creating","pending"]);
   if(upd.error)return out({error:"E-Wallet payment save failed; retry callback"},500);
  }else if(failed)await db.from("ewallet_topup_orders").update({status:newStatus,updated_at:new Date().toISOString()}).eq("id",e.data.id).in("status",["creating","pending"]);
  return out({received:true,success:event==="transaction.paid",transaction_type:"ewallet_topup_pending_admin_fulfillment"});
 }catch(e){console.error("ksp-mitepay-webhook",e instanceof Error?e.message:"unknown");return out({error:"Callback processing failed"},500);}
});