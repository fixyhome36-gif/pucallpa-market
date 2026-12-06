-- Only administrators can author support replies, including at INSERT time.
alter policy support_insert on public.support_requests with check (
 user_id = (select auth.uid()) and status = 'open' and response = '' and
 (order_id is null or exists(select 1 from public.orders o where o.id = order_id and o.user_id = (select auth.uid())))
);
