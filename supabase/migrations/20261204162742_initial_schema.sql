create table public.events (
    id uuid primary key default gen_random_uuid(),
    owner_id uuid not null references auth.users (id) on delete cascade,
    name text not null check (char_length(btrim(name)) between 1 and 120),
    event_date date not null,
    event_time time not null,
    capacity integer not null check (capacity > 0),
    image_url text,
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now()
);

create table public.attendees (
    id uuid primary key default gen_random_uuid(),
    event_id uuid not null references public.events (id) on delete cascade,
    full_name text not null check (char_length(btrim(full_name)) between 1 and 120),
    email text not null check (char_length(btrim(email)) between 3 and 254),
    phone text,
    ticket_code text not null unique,
    created_at timestamptz not null default now(),
    checked_in_at timestamptz
);

create unique index attendees_event_email_unique
    on public.attendees (event_id, lower(email));

create index attendees_event_created_at_idx
    on public.attendees (event_id, created_at desc);

create index attendees_event_checked_in_at_idx
    on public.attendees (event_id, checked_in_at)
    where checked_in_at is not null;

create or replace function public.set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
    new.updated_at = now();
    return new;
end;
$$;

create trigger events_set_updated_at
    before update on public.events
    for each row
    execute function public.set_updated_at();

alter table public.events enable row level security;
alter table public.attendees enable row level security;

create policy events_select_own
    on public.events for select to authenticated
    using (owner_id = (select auth.uid()));

create policy events_insert_own
    on public.events for insert to authenticated
    with check (owner_id = (select auth.uid()));

create policy events_update_own
    on public.events for update to authenticated
    using (owner_id = (select auth.uid()))
    with check (owner_id = (select auth.uid()));

create policy events_delete_own
    on public.events for delete to authenticated
    using (owner_id = (select auth.uid()));

create policy attendees_select_own_events
    on public.attendees for select to authenticated
    using (
        exists (
            select 1
            from public.events
            where events.id = attendees.event_id
              and events.owner_id = (select auth.uid())
        )
    );

create policy attendees_insert_own_events
    on public.attendees for insert to authenticated
    with check (
        exists (
            select 1
            from public.events
            where events.id = attendees.event_id
              and events.owner_id = (select auth.uid())
        )
    );

create policy attendees_update_own_events
    on public.attendees for update to authenticated
    using (
        exists (
            select 1
            from public.events
            where events.id = attendees.event_id
              and events.owner_id = (select auth.uid())
        )
    )
    with check (
        exists (
            select 1
            from public.events
            where events.id = attendees.event_id
              and events.owner_id = (select auth.uid())
        )
    );

create policy attendees_delete_own_events
    on public.attendees for delete to authenticated
    using (
        exists (
            select 1
            from public.events
            where events.id = attendees.event_id
              and events.owner_id = (select auth.uid())
        )
    );

grant usage on schema public to authenticated;
grant select, insert, update, delete on public.events to authenticated;
grant select, insert, update, delete on public.attendees to authenticated;
revoke all on public.events, public.attendees from anon;
