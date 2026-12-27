cat <<'SQL'
create role anon;create role authenticated;create role service_role bypassrls;
create schema auth;create table auth.users(id uuid primary key,email text);
create function auth.uid() returns uuid language sql as $$select current_setting('test.uid')::uuid$$;
grant usage on schema auth to authenticated;
SQL
for f in supabase/migrations/*.sql;do [[ "$f" == *clip_expiry* ]] || cat "$f"; echo;done
cat <<'SQL'
insert into auth.users select md5(i::text)::uuid,i||'@invalid.example' from generate_series(1,10000) i;
insert into profiles(id,display_name) select id,'Member' from auth.users;
insert into subscriptions select id,now()+interval '30 days' from auth.users;
insert into support_tickets(user_id,payload) select id,'{"message":"Booking"}' from auth.users;
insert into discussions(user_id,payload) select id,'{"topic":"Careers","body":"Example"}' from auth.users;
insert into listings(kind,title,description,host_id,capacity,published,starts_at) select 'workshop','Session','Example',md5('1')::uuid,20,true,now()+interval '1 hour' from generate_series(1,20);
analyze;
SQL
