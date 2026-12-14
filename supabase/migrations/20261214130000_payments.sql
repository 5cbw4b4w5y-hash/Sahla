-- Etappe 3: Bezahlung ohne Zahlungsanbieter (Testphase Luxor).
-- Agentur überweist per InstaPay oder Wallet und meldet es in der App,
-- die Verwaltung bestätigt den Eingang und hakt die Auszahlung an den
-- Fahrer ab. Ein Anbieter wie Paymob kann später method = 'gateway' setzen.

alter table settings
  add column if not exists pay_instapay text,
  add column if not exists pay_wallet text;

create type payment_status as enum ('due', 'reported', 'confirmed');

create table payments (
  request_id uuid primary key references requests on delete cascade,
  customer_id uuid not null references profiles on delete cascade,
  driver_id uuid not null references profiles on delete cascade,
  amount int not null,          -- zahlt die Agentur (mit Provision)
  driver_amount int not null,   -- bekommt der Fahrer
  status payment_status not null default 'due',
  method text,                  -- instapay, wallet, bank, gateway
  reference text,               -- Referenznummer der Überweisung
  reported_at timestamptz,
  confirmed_at timestamptz,
  paid_out_at timestamptz,      -- Fahrer ausgezahlt
  created_at timestamptz not null default now()
);

alter table payments enable row level security;
create policy "Zahlung lesen" on payments for select
  using (customer_id = auth.uid() or driver_id = auth.uid() or my_role() = 'admin');
grant select on payments to authenticated;
grant usage on type payment_status to authenticated;

-- Angebot annehmen legt die offene Zahlung an.
create or replace function accept_offer(offer_id uuid) returns void
language plpgsql security definer set search_path = public as $$
declare o offers;
begin
  select * into o from offers where id = offer_id;
  if not exists (
    select 1 from requests
    where id = o.request_id and customer_id = auth.uid() and status = 'open'
  ) then
    raise exception 'not allowed';
  end if;
  update offers set status = case when id = offer_id then 'accepted'::offer_status
                                  else 'rejected'::offer_status end
    where request_id = o.request_id;
  update requests set status = 'booked' where id = o.request_id;
  insert into payments (request_id, customer_id, driver_id, amount, driver_amount)
    values (o.request_id, auth.uid(), o.driver_id, o.customer_price, o.driver_price);
end $$;

-- Agentur meldet die Überweisung.
create function report_payment(p_request uuid, p_method text, p_reference text)
returns void language plpgsql security definer set search_path = public as $$
begin
  update payments set status = 'reported', method = p_method,
         reference = nullif(trim(p_reference), ''), reported_at = now()
   where request_id = p_request and customer_id = auth.uid() and status = 'due';
  if not found then raise exception 'not allowed'; end if;
end $$;

-- Verwaltung bestätigt den Eingang bzw. die Auszahlung an den Fahrer.
create function confirm_payment(p_request uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  if my_role() <> 'admin' then raise exception 'not allowed'; end if;
  update payments set status = 'confirmed', confirmed_at = now()
   where request_id = p_request;
end $$;

-- Auszahlung an den Fahrer erst nach der Fahrt (Sherif, 14.12.2026).
create function mark_paid_out(p_request uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  if my_role() <> 'admin' then raise exception 'not allowed'; end if;
  update payments p set paid_out_at = now()
   from requests r
   where p.request_id = p_request and r.id = p.request_id
     and p.status = 'confirmed' and r.pickup_at <= now();
  if not found then raise exception 'not yet'; end if;
end $$;

revoke execute on function report_payment(uuid, text, text), confirm_payment(uuid), mark_paid_out(uuid) from public, anon;
grant execute on function report_payment(uuid, text, text), confirm_payment(uuid), mark_paid_out(uuid) to authenticated;

alter publication supabase_realtime add table payments;

-- Testphase ohne Provision (Sherif, 14.12.2026).
update settings set commission_percent = 0;
