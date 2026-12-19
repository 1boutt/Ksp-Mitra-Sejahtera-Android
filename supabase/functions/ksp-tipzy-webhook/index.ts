import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";
const json=(body:unknown,status=200)=>new Response(JSON.stringify(body),{status,headers:{"Content-Type":"application/json","Cache-Control":"no-store"}});
function bytes(v:string):Uint8Array|null{if(!/^[0-9a-f]{64}$/i.test(v))return null;const a=new Uint8Array(32);for(let i=0;i<32;i++)a[i]=parseInt(v.slice(i*2,i*2+2),16);return a;}
async function valid(raw:string,sig:string,secret:string,body:unknown){const supplied=bytes(sig.trim());if(!supplied)return false;const key=await crypto.subtle.importKey("raw",new TextEncoder().encode(secret),{name:"HMAC",hash:"SHA-256"},false,["verify"]);for(const v of [...new Set([raw,JSON.stringify(body)])])if(await crypto.subtle.verify("HMAC",key,supplied,new TextEncoder().encode(v)))return true;return false;}
Deno.serve(async(req:Request)=>{
 if(req.method==="GET")return json({service:"Ksp Mitra Sejahtera Tipzy Callback",status:"ready"});
 if(req.method!=="POST")return json({error:"Method not allowed"},405);
 try{
  const secret=Deno.env.get("TIPZY_CALLBACK_SECRET")?.trim(),url=Deno.env.get("SUPABASE_URL")?.trim(),keys=Deno.env.get("SUPABASE_SECRET_KEYS"),serviceKey=keys?JSON.parse(keys).default:Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if(!secret||!url||!serviceKey)return json({error:"Server configuration unavailable"},503);
  const raw=await req.text();if(!raw||raw.length>256000)return json({error:"Invalid callback body"},400);
  let body:any;try{body=JSON.parse(raw);}catch{return json({error:"Invalid JSON"},400);}
  const signature=req.headers.get("X-Tipzy-Signature")??"";
  if(!signature||!(await valid(raw,signature,secret,body)))return json({error:"Invalid callback signature"},401);
  if(String(body?.event??"")!=="payment.success")return json({received:true,ignored:true});
  const data=body?.data??{},providerId=String(data.id??data.transaction_id??"").trim(),status=String(data.status??"").toLowerCase(),amount=Number(data.amount);
  if(!providerId||status!=="success"||!Number.isFinite(amount)||amount<=0)return json({error:"Invalid payment fields"},400);
  const admin=createClient(url,serviceKey,{auth:{persistSession:false}});
  const {data:walletTx,error:walletError}=await admin.from("member_wallet_topup_transactions")
   .select("id,amount,currency,status,tipzy_transaction_id").eq("tipzy_transaction_id",providerId).maybeSingle();
  if(walletError){console.error("KSP topup lookup",walletError.message);return json({error:"Unable to look up transaction"},500);}
  const at=data.paid_at?new Date(data.paid_at):new Date(),paidAt=Number.isNaN(at.getTime())?new Date().toISOString():at.toISOString();
  if(walletTx){
   if(walletTx.currency!=="IDR"||Math.round(Number(walletTx.amount)*100)!==Math.round(amount*100))return json({error:"Amount or currency mismatch"},400);
   const {error:audit}=await admin.from("member_wallet_topup_transactions").update({last_webhook_at:new Date().toISOString(),last_webhook_payload:body,updated_at:new Date().toISOString()}).eq("id",walletTx.id);
   if(audit)return json({error:"Unable to record callback"},500);
   const {error:complete}=await admin.rpc("complete_member_wallet_topup",{p_transaction_id:walletTx.id,p_paid_at:paidAt,p_paid_amount:amount});
   if(complete){console.error("KSP wallet topup completion",complete.message);return json({error:"Top up update failed; retry callback"},500);}
   return json({received:true,success:true,transaction_type:"member_wallet_topup"});
  }
  const {data:creditTx,error:creditError}=await admin.from("tipzy_payment_transactions")
   .select("id,amount,currency,status,tipzy_transaction_id,transaction_type")
   .eq("tipzy_transaction_id",providerId).maybeSingle();
  if(creditError){console.error("KSP credit payment lookup",creditError.message);return json({error:"Unable to look up credit payment"},500);}
  if(!creditTx)return json({error:"Transaction not found"},404);
  if(creditTx.currency!=="IDR"||Math.round(Number(creditTx.amount)*100)!==Math.round(amount*100))return json({error:"Amount or currency mismatch"},400);
  const {error:audit}=await admin.from("tipzy_payment_transactions").update({last_webhook_at:new Date().toISOString(),last_webhook_payload:body,updated_at:new Date().toISOString()}).eq("id",creditTx.id);
  if(audit)return json({error:"Unable to record callback"},500);
  const {error:complete}=await admin.rpc("complete_tipzy_payment",{p_transaction_id:creditTx.id,p_paid_at:paidAt,p_paid_amount:amount});
  if(complete){console.error("KSP credit payment completion",complete.message);return json({error:"Credit payment update failed; retry callback"},500);}
  return json({received:true,success:true,transaction_type:creditTx.transaction_type});
 }catch(e){console.error("ksp-tipzy-webhook",e instanceof Error?e.message:"unknown");return json({error:"Internal callback processing error"},500);}
});