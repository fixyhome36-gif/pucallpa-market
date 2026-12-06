-- Integration/security checks. All test users, orders, stock changes and roles roll back.
begin;
insert into auth.users(id,email,email_confirmed_at,raw_user_meta_data) values
 ('a1111111-1111-4111-8111-111111111111','market-customer-a@example.invalid',now(),'{}'),
 ('b2222222-2222-4222-8222-222222222222','market-customer-b@example.invalid',now(),'{"role":"admin"}'),
 ('c3333333-3333-4333-8333-333333333333','market-operator@example.invalid',now(),'{}');
insert into market_private.administrators values ('market-operator@example.invalid');
select set_config('request.jwt.claim.sub','a1111111-1111-4111-8111-111111111111',true);
set local role authenticated;
do $$
declare oid uuid; retry uuid; n int;
begin
 if public.market_is_admin() then raise exception 'Customer received admin privileges'; end if;
 oid := public.market_submit_order('d4444444-4444-4444-8444-444444444444',
 '{"receiver":"Cliente Verificador","phone":"999999999","address":"Jr. Ucayali 123","zone":"centro"}',
 '[{"id":0,"qty":1},{"id":1,"qty":1}]',3700);
 retry := public.market_submit_order('d4444444-4444-4444-8444-444444444444',
 '{"receiver":"Cliente Verificador","phone":"999999999","address":"Jr. Ucayali 123","zone":"centro"}',
 '[{"id":0,"qty":1},{"id":1,"qty":1}]',3700);
 if oid<>retry then raise exception 'Idempotency failed'; end if;
 perform set_config('market.test_order',oid::text,true);
 if (select count(*) from public.fulfillments where order_id=oid)<>2 then raise exception 'Multi-store deliveries failed'; end if;
 if (select subtotal from public.orders where id=oid)<>2900 then raise exception 'Non-member pricing failed'; end if;
 if (select stock from public.products where id=0)<>29 then raise exception 'Stock reservation failed'; end if;
 begin
  perform public.market_submit_order(gen_random_uuid(),'{"receiver":"Cliente Verificador","phone":"999999999","address":"Jr. Ucayali 123","zone":"centro"}','[{"id":0,"qty":1}]',1);
  raise exception 'TEST_EXPECTED_REJECTION';
 exception when others then if sqlerrm='TEST_EXPECTED_REJECTION' then raise; end if; end;
 begin
  update public.orders set subtotal=1 where id=oid;
  raise exception 'TEST_EXPECTED_REJECTION';
 exception when insufficient_privilege then null; end;
 begin
  perform public.market_advance_delivery((select id from public.fulfillments where order_id=oid limit 1),1);
  raise exception 'TEST_EXPECTED_REJECTION';
 exception when others then if sqlerrm='TEST_EXPECTED_REJECTION' then raise; end if; end;
 perform public.market_cancel_order(oid,'Cambio de planes');
 if (select stock from public.products where id=0)<>30 then raise exception 'Cancellation stock restore failed'; end if;
 perform public.market_cancel_order(oid,'Reintento de cancelación');
 if (select stock from public.products where id=0)<>30 then raise exception 'Duplicate cancellation restored stock twice'; end if;
end $$;
reset role;
select set_config('request.jwt.claim.sub','b2222222-2222-4222-8222-222222222222',true);
set local role authenticated;
do $$ begin
 if public.market_is_admin() then raise exception 'Editable user metadata granted admin'; end if;
 if exists(select 1 from public.orders) or exists(select 1 from public.order_items) or exists(select 1 from public.fulfillments) or exists(select 1 from public.order_events) then raise exception 'Cross-user RLS leak'; end if;
 begin
  perform public.market_cancel_order(current_setting('market.test_order')::uuid,'Intento no autorizado');
  raise exception 'TEST_EXPECTED_REJECTION';
 exception when others then if sqlerrm='TEST_EXPECTED_REJECTION' then raise; end if; end;
 begin
  insert into public.support_requests(order_id,message) values(current_setting('market.test_order')::uuid,'Solicitud sobre un pedido ajeno');
  raise exception 'TEST_EXPECTED_REJECTION';
 exception when insufficient_privilege then null; end;
 begin
  insert into public.support_requests(message,response) values('Solicitud de verificación','Respuesta falsa de administración');
  raise exception 'TEST_EXPECTED_REJECTION';
 exception when insufficient_privilege then null; end;
 update public.products set price=1,member_price=1 where id=0;
 if (select price from public.products where id=0)=1 then raise exception 'Customer changed catalog'; end if;
end $$;
reset role;
insert into public.memberships values ('a1111111-1111-4111-8111-111111111111',now()+interval '1 day');
select set_config('request.jwt.claim.sub','a1111111-1111-4111-8111-111111111111',true);
set local role authenticated;
select public.market_submit_order('e5555555-5555-4555-8555-555555555555','{"receiver":"Cliente Verificador","phone":"999999999","address":"Jr. Ucayali 123","zone":"centro"}','[{"id":0,"qty":1}]',2000);
do $$ begin
 if (select savings from public.orders where request_id='e5555555-5555-4555-8555-555555555555')<>200 then raise exception 'Membership pricing failed'; end if;
end $$;
reset role;
select set_config('request.jwt.claim.sub','c3333333-3333-4333-8333-333333333333',true);
set local role authenticated;
do $$ declare d uuid; oid uuid; begin
 if not public.market_is_admin() then raise exception 'Verified operator denied access'; end if;
 select o.id into oid from public.orders o where request_id='e5555555-5555-4555-8555-555555555555';
 select id into d from public.fulfillments where order_id=oid;
 perform public.market_advance_delivery(d,1);
 begin
  perform public.market_cancel_order(oid,'Ya comenzó preparación');
  raise exception 'TEST_EXPECTED_REJECTION';
 exception when others then if sqlerrm='TEST_EXPECTED_REJECTION' then raise; end if; end;
 perform public.market_advance_delivery(d,2);
 perform public.market_advance_delivery(d,3);
 if (select step from public.fulfillments where id=d)<>3 then raise exception 'Delivery transition failed'; end if;
end $$;
reset role;
select 'PASS: pricing, stock, idempotency, cancellation, delivery transitions, RLS and admin permissions' as verification;
rollback;
