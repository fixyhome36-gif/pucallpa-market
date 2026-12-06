alter table public.support_requests add column response text not null default '' check(length(response)<=2000);
alter table public.support_requests add constraint support_resolution_response check(status='open' or length(trim(response))>=3);
grant update(response) on public.support_requests to authenticated;
