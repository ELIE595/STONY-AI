-- 100 000 installations et 3 millions d'événements fictifs
insert into public.installs(id,key_hash,consent,version,lang,country,edition) select ('00000000-0000-4000-8000-'||lpad(to_hex(i),12,'0'))::uuid, encode(sha256(rpad('k'||i,43,'x')::bytea),'hex'), 'stats','1.24.1','fr','KE','zip' from generate_series(1,100000) i;
insert into public.events(install_id,name,at) select ('00000000-0000-4000-8000-'||lpad(to_hex(1+(i%100000)),12,'0'))::uuid,'app_start',now()-(i%300)*interval '1 day' from generate_series(1,3000000) i;
analyze;
