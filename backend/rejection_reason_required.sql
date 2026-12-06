alter table public.fulfillments drop constraint rejection_valid;
alter table public.fulfillments add constraint rejection_valid check(not rejected or (step=0 and rejection_reason is not null and length(trim(rejection_reason)) between 5 and 250));
