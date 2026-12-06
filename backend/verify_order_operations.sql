begin;
do $$
declare customer uuid:=gen_random_uuid(); other_user uuid:=gen_random_uuid(); operator uuid:=gen_random_uuid(); s1 bigint; s2 bigint; p1 bigint; p2 bigint; z text:='verify-'||gen_random_uuid()::text;
begin
 insert into auth.users(id,email,email_confirmed_at,raw_user_meta_data) values(customer,'ops-customer-'||customer||'@example.invalid',now(),'{}'),(other_user,'ops-other-'||other_user||'@example.invalid',now(),'{}'),(operator,'ops-admin-'||operator||'@example.invalid',now(),'{}');
 insert into market_private.administrators values('ops-admin-'||operator||'@example.invalid');
 insert into public.stores(name,category)values('Verify food '||customer,'Comida')returning id into s1;
 insert into public.stores(name,category)values('Verify market '||customer,'Mercado')returning id into s2;
 insert into public.products(store_id,name,description,price,member_price,stock)values(s1,'Verify product A','integration',1000,900,7)returning id into p1;
 insert into public.products(store_id,name,description,price,member_price,stock)values(s2,'Verify product B','integration',2000,1800,7)returning id into p2;
 insert into public.delivery_zones(id,name,fee)values(z,'Verify zone',400);
 perform set_config('ops.customer',customer::text,true); perform set_config('ops.other',other_user::text,true); perform set_config('ops.admin',operator::text,true);
 perform set_config('ops.p1',p1::text,true); perform set_config('ops.p2',p2::text,true);
 perform set_config('ops.cart',jsonb_build_array(jsonb_build_object('id',p1,'qty',1),jsonb_build_object('id',p2,'qty',1))::text,true);
 perform set_config('ops.delivery',jsonb_build_object('receiver','Cliente Verificador','phone','999999999','address','Calle de prueba 123','zone',z)::text,true);
end $$;
select set_config('request.jwt.claim.sub',current_setting('ops.customer'),true);
set local role authenticated;
do $$declare oid uuid; begin
 oid:=public.market_submit_order(gen_random_uuid(),current_setting('ops.delivery')::jsonb,current_setting('ops.cart')::jsonb,3800);
 perform set_config('ops.order1',oid::text,true);
 if (select count(*) from public.user_notifications where order_id=oid)<>1 then raise exception 'Missing order notice';end if;
 begin perform public.market_reject_delivery((select id from public.fulfillments where order_id=oid limit 1),'Motivo de prueba');raise exception 'EXPECTED_ADMIN_DENIAL';exception when others then if sqlerrm='EXPECTED_ADMIN_DENIAL' then raise;end if;end;
end $$;
reset role;
select set_config('request.jwt.claim.sub',current_setting('ops.admin'),true);
set local role authenticated;
do $$declare d uuid;begin
 select f.id into d from public.fulfillments f join public.order_items i on i.order_id=f.order_id and i.store_id=f.store_id where f.order_id=current_setting('ops.order1')::uuid and i.product_id=current_setting('ops.p1')::bigint;
 perform public.market_reject_delivery(d,'Producto no disponible');
 perform public.market_reject_delivery(d,'Reintento de rechazo');
 if (select stock from public.products where id=current_setting('ops.p1')::bigint)<>7 then raise exception 'Rejection restored stock twice or not at all';end if;
 if (select rejected_amount from public.orders where id=current_setting('ops.order1')::uuid)<>1400 then raise exception 'Rejection total incorrect';end if;
 begin perform public.market_advance_delivery(d,1);raise exception 'EXPECTED_REJECTED_DENIAL';exception when others then if sqlerrm='EXPECTED_REJECTED_DENIAL' then raise;end if;end;
end $$;
reset role;
select set_config('request.jwt.claim.sub',current_setting('ops.customer'),true);
set local role authenticated;
do $$declare oid uuid:=current_setting('ops.order1')::uuid;begin
 if (select count(*) from public.user_notifications where order_id=oid)<>2 then raise exception 'Duplicate or missing rejection notice';end if;
 perform public.market_cancel_order(oid,'Ya no necesito el pedido');
 perform public.market_cancel_order(oid,'Reintento de cancelación');
 if (select min(stock) from public.products where id in(current_setting('ops.p1')::bigint,current_setting('ops.p2')::bigint))<>7 or (select max(stock) from public.products where id in(current_setting('ops.p1')::bigint,current_setting('ops.p2')::bigint))<>7 then raise exception 'Partial rejection then cancel double-restored stock';end if;
 perform set_config('ops.notice',(select id::text from public.user_notifications where order_id=oid limit 1),true);
 oid:=public.market_submit_order(gen_random_uuid(),current_setting('ops.delivery')::jsonb,current_setting('ops.cart')::jsonb,3800);
 perform set_config('ops.order2',oid::text,true);
end $$;
reset role;
select set_config('request.jwt.claim.sub',current_setting('ops.other'),true);
set local role authenticated;
do $$declare affected int;begin
 if exists(select 1 from public.user_notifications) then raise exception 'Notifications leaked to other user';end if;
 update public.user_notifications set read_at=now() where id=current_setting('ops.notice')::uuid;get diagnostics affected=row_count;
 if affected<>0 then raise exception 'Cross-user notice marked read';end if;
 begin insert into public.user_notifications(user_id,kind,title,body)values(auth.uid(),'order','Forged','Forged');raise exception 'EXPECTED_INSERT_DENIAL';exception when insufficient_privilege then null;end;
 begin update public.user_notifications set title='Forged';raise exception 'EXPECTED_EDIT_DENIAL';exception when insufficient_privilege then null;end;
end $$;
reset role;
select set_config('request.jwt.claim.sub',current_setting('ops.admin'),true);
set local role authenticated;
do $$declare d1 uuid;d2 uuid;oid uuid:=current_setting('ops.order2')::uuid;begin
 select f.id into d1 from public.fulfillments f join public.order_items i on i.order_id=f.order_id and i.store_id=f.store_id where f.order_id=oid and i.product_id=current_setting('ops.p1')::bigint;
 select id into d2 from public.fulfillments where order_id=oid and id<>d1;
 perform public.market_advance_delivery(d1,1);
 begin perform public.market_reject_delivery(d1,'Rechazo fuera de tiempo');raise exception 'EXPECTED_LATE_DENIAL';exception when others then if sqlerrm='EXPECTED_LATE_DENIAL' then raise;end if;end;
 perform public.market_reject_delivery(d2,'Comercio sin disponibilidad');
 perform public.market_advance_delivery(d1,2);perform public.market_advance_delivery(d1,3);
 if (select rejected_amount from public.orders where id=oid)<>2400 then raise exception 'Mixed delivery total incorrect';end if;
end $$;
reset role;
select set_config('request.jwt.claim.sub',current_setting('ops.customer'),true);
set local role authenticated;
do $$declare oid uuid;ticket uuid;begin
 if (select count(*) from public.user_notifications where order_id=current_setting('ops.order2')::uuid)<>5 then raise exception 'Missing status notice';end if;
 update public.user_notifications set read_at=now() where id=current_setting('ops.notice')::uuid;
 if (select read_at is null from public.user_notifications where id=current_setting('ops.notice')::uuid)then raise exception 'Owner cannot mark notice';end if;
 insert into public.support_requests(message,order_id)values('Necesito ayuda con este pedido',current_setting('ops.order2')::uuid)returning id into ticket;
 perform set_config('ops.ticket',ticket::text,true);
 oid:=public.market_submit_order(gen_random_uuid(),current_setting('ops.delivery')::jsonb,current_setting('ops.cart')::jsonb,3800);
 perform set_config('ops.order3',oid::text,true);
end $$;
reset role;
select set_config('request.jwt.claim.sub',current_setting('ops.admin'),true);
set local role authenticated;
do $$declare d record;oid uuid:=current_setting('ops.order3')::uuid;begin
 for d in select id from public.fulfillments where order_id=oid loop perform public.market_reject_delivery(d.id,'No se puede atender hoy');end loop;
 if (select subtotal+shipping-rejected_amount from public.orders where id=oid)<>0 then raise exception 'All-rejected total should be zero';end if;
 update public.support_requests set status='resolved',response='Recibimos tu consulta y revisamos el pedido.' where id=current_setting('ops.ticket')::uuid;
end $$;
reset role;
select set_config('request.jwt.claim.sub',current_setting('ops.customer'),true);
set local role authenticated;
do $$begin
 if not exists(select 1 from public.user_notifications where kind='support' and body like 'Recibimos tu consulta%')then raise exception 'No support response notice';end if;
 begin perform public.market_cancel_order(current_setting('ops.order3')::uuid,'Cancelar pedido rechazado');raise exception 'EXPECTED_CLOSED_DENIAL';exception when others then if sqlerrm='EXPECTED_CLOSED_DENIAL' then raise;end if;end;
end $$;
reset role;
rollback;
select 'PASS: rejection, adjusted totals, stock once, delivery transitions, persistent notices, support and owner RLS' as verification;

