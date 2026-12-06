alter table public.fulfillments add column rejected boolean not null default false, add column rejection_reason text;
alter table public.fulfillments add constraint rejection_valid check(not rejected or (step=0 and length(trim(rejection_reason)) between 5 and 250));
alter table public.orders add column rejected_amount int not null default 0 check(rejected_amount>=0 and rejected_amount<=subtotal+shipping);

create table public.user_notifications(
 id uuid primary key default gen_random_uuid(), user_id uuid not null references auth.users on delete cascade,
 order_id uuid references public.orders on delete cascade, kind text not null check(kind in ('order','support')),
 title text not null, body text not null, created_at timestamptz not null default now(), read_at timestamptz,
 event_id bigint unique references public.order_events on delete cascade
);
create index notifications_user_created on public.user_notifications(user_id,created_at desc);
create index notifications_order on public.user_notifications(order_id);
alter table public.user_notifications enable row level security;
revoke all on public.user_notifications from public,anon,authenticated;
grant select,update(read_at) on public.user_notifications to authenticated;
create policy notification_read on public.user_notifications for select to authenticated using(user_id=(select auth.uid()));
create policy notification_mark_read on public.user_notifications for update to authenticated using(user_id=(select auth.uid())) with check(user_id=(select auth.uid()));

create function market_private.order_notice() returns trigger language plpgsql security definer set search_path='' as $$
begin
 insert into public.user_notifications(user_id,order_id,kind,title,body,event_id)
 select o.user_id,o.id,'order','Pedido PM-'||upper(left(o.id::text,8)),new.message,new.id from public.orders o where o.id=new.order_id;
 return new;
end $$;
revoke all on function market_private.order_notice() from public,anon,authenticated;
create trigger order_notice after insert on public.order_events for each row execute function market_private.order_notice();

create function market_private.support_notice() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if new.response is distinct from old.response and length(trim(new.response))>=3 then
  insert into public.user_notifications(user_id,order_id,kind,title,body)
  values(new.user_id,new.order_id,'support','Respuesta de soporte',new.response);
 end if;
 return new;
end $$;
revoke all on function market_private.support_notice() from public,anon,authenticated;
create trigger support_notice after update of response on public.support_requests for each row execute function market_private.support_notice();

create function market_private.reject_delivery(delivery_id uuid, reason text) returns void language plpgsql security definer set search_path='' as $$
declare f public.fulfillments; o public.orders; line record; removed int;
begin
 if auth.uid() is null or not market_private.is_admin() then raise exception 'Acceso reservado a administración.'; end if;
 if length(trim(coalesce(reason,''))) not between 5 and 250 then raise exception 'Indica un motivo de 5 a 250 caracteres.'; end if;
 select * into f from public.fulfillments where id=delivery_id;
 if not found then raise exception 'Entrega no disponible.'; end if;
 select * into o from public.orders where id=f.order_id for update;
 select * into f from public.fulfillments where id=delivery_id;
 if f.rejected then return; end if;
 if o.cancelled or f.step<>0 then raise exception 'Solo puedes rechazar una entrega pendiente de aceptación.'; end if;
 for line in select * from public.order_items i where i.order_id=f.order_id and i.store_id=f.store_id order by i.product_id loop
  update public.products set stock=stock+line.quantity where id=line.product_id;
 end loop;
 select coalesce(sum(i.quantity*i.unit_price),0)+f.shipping into removed from public.order_items i where i.order_id=f.order_id and i.store_id=f.store_id;
 update public.fulfillments set rejected=true,rejection_reason=trim(reason),updated_at=now() where id=f.id;
 update public.orders set rejected_amount=rejected_amount+removed where id=o.id;
 insert into public.order_events(order_id,message) values(o.id,f.store_name||': entrega rechazada. '||trim(reason)||' Se descontaron S/ '||to_char(removed/100.0,'FM999999990.00')||' del total.');
end $$;
revoke all on function market_private.reject_delivery(uuid,text) from public,anon;
grant execute on function market_private.reject_delivery(uuid,text) to authenticated;
create function public.market_reject_delivery(delivery_id uuid,reason text) returns void language sql security invoker set search_path='' as $$select market_private.reject_delivery(delivery_id,reason)$$;
revoke all on function public.market_reject_delivery(uuid,text) from public,anon;
grant execute on function public.market_reject_delivery(uuid,text) to authenticated;

create or replace function market_private.advance_delivery(delivery_id uuid,next_step int) returns void language plpgsql security definer set search_path='' as $$
declare f public.fulfillments; o public.orders;
begin
 if auth.uid() is null or not market_private.is_admin() then raise exception 'Acceso reservado a administración.'; end if;
 select * into f from public.fulfillments where id=delivery_id;
 if not found then raise exception 'Entrega no disponible.'; end if;
 select * into o from public.orders where id=f.order_id for update;
 select * into f from public.fulfillments where id=delivery_id;
 if o.cancelled or f.rejected or next_step <> f.step+1 or next_step>3 or next_step is null then raise exception 'Cambio de estado no permitido.'; end if;
 update public.fulfillments set step=next_step,updated_at=now() where id=delivery_id;
 insert into public.order_events(order_id,message) values(f.order_id,f.store_name||': '||(array['Recibido','Aceptado y preparando','En camino','Entregado'])[next_step+1]);
end $$;

create or replace function market_private.cancel_order(order_id uuid,reason text) returns void language plpgsql security definer set search_path='' as $$
declare o public.orders; line record;
begin
 if auth.uid() is null then raise exception 'Inicia sesión.'; end if;
 select * into o from public.orders where id=order_id for update;
 if not found or (o.user_id<>auth.uid() and not market_private.is_admin()) then raise exception 'Pedido no disponible.'; end if;
 if o.cancelled then return; end if;
 if not exists(select 1 from public.fulfillments f where f.order_id=o.id and not f.rejected) then raise exception 'Todas las entregas ya fueron rechazadas.'; end if;
 if exists(select 1 from public.fulfillments f where f.order_id=o.id and f.step>0) then raise exception 'El pedido ya está en preparación. Contacta a soporte.'; end if;
 if length(trim(coalesce(reason,''))) not between 5 and 250 then raise exception 'Indica el motivo de cancelación.'; end if;
 for line in select i.* from public.order_items i join public.fulfillments f on f.order_id=i.order_id and f.store_id=i.store_id where i.order_id=o.id and not f.rejected order by i.product_id loop
  update public.products set stock=stock+line.quantity where id=line.product_id;
 end loop;
 update public.orders set cancelled=true,cancel_reason=trim(reason) where id=o.id;
 insert into public.order_events(order_id,message) values(o.id,'Pedido cancelado: '||trim(reason));
end $$;

alter publication supabase_realtime add table public.user_notifications;

