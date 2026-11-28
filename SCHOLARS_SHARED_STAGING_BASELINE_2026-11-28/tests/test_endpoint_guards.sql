-- Disposable local test of the endpoint guard decision logic.
-- Mirrors the accept/reject conditions in 00_initialization.sql and
-- 00_preflight.sql for the two accepted staging profiles of project
-- aqhktriwaglvvrchxmtd. No hosted database is touched.
\set ON_ERROR_STOP off

create or replace function pg_temp.guard_check(
  p_case text, p_host text, p_port text, p_user text, p_dbname text,
  p_target_ref text, p_expect_accept boolean
) returns void language plpgsql as $$
declare
  _host text := p_host;
  _port text := p_port;
  _user text := p_user;
  _dbname text := p_dbname;
  _ok boolean := false;
  _raised boolean := false;
begin
  begin
    if _host = 'db.aqhktriwaglvvrchxmtd.supabase.co'
       and _port = '5432'
       and _user = 'postgres'
       and _dbname = 'postgres' then
      _ok := true;
    elsif _host = 'aws-0-eu-west-1.pooler.supabase.com'
       and _port = '5432'
       and _user = 'postgres.aqhktriwaglvvrchxmtd'
       and _dbname = 'postgres' then
      _ok := true;
    end if;
    if not _ok then
      raise exception 'refusing unexpected connection endpoint: host=%, port=%, user=%, dbname=%',
        _host, _port, _user, _dbname;
    end if;
  exception when others then
    _raised := true;
  end;
  if _raised = p_expect_accept then
    raise exception 'guard logic mismatch for %: host=% port=% user=% dbname=% (expected accept=%)',
      p_case, _host, _port, _user, _dbname, p_expect_accept;
  end if;
  raise notice '%: host=% port=% user=% dbname=% -> accept=% (OK)',
    p_case, _host, _port, _user, _dbname, _ok;
end $$;

select pg_temp.guard_check('pooler_session_endpoint',
  'aws-0-eu-west-1.pooler.supabase.com', '5432', 'postgres.aqhktriwaglvvrchxmtd', 'postgres',
  'aqhktriwaglvvrchxmtd', true);
select pg_temp.guard_check('direct_staging_endpoint',
  'db.aqhktriwaglvvrchxmtd.supabase.co', '5432', 'postgres', 'postgres',
  'aqhktriwaglvvrchxmtd', true);
select pg_temp.guard_check('incorrect_user_on_pooler',
  'aws-0-eu-west-1.pooler.supabase.com', '5432', 'postgres', 'postgres',
  'aqhktriwaglvvrchxmtd', false);
select pg_temp.guard_check('wrong_port_on_pooler',
  'aws-0-eu-west-1.pooler.supabase.com', '5433', 'postgres.aqhktriwaglvvrchxmtd', 'postgres',
  'aqhktriwaglvvrchxmtd', false);
select pg_temp.guard_check('production_host_reference',
  'db.cmdglabohpttgfofcmqc.supabase.co', '5432', 'postgres', 'postgres',
  'aqhktriwaglvvrchxmtd', false);
select pg_temp.guard_check('production_pooler_reference',
  'aws-0-eu-west-1.pooler.supabase.com', '5432', 'postgres.cmdglabohpttgfofcmqc', 'postgres',
  'aqhktriwaglvvrchxmtd', false);
select pg_temp.guard_check('wrong_dbname_on_pooler',
  'aws-0-eu-west-1.pooler.supabase.com', '5432', 'postgres.aqhktriwaglvvrchxmtd', 'otherdb',
  'aqhktriwaglvvrchxmtd', false);
select pg_temp.guard_check('unexpected_endpoint',
  '127.0.0.1', '5433', 'postgres', 'postgres',
  'aqhktriwaglvvrchxmtd', false);

select 'endpoint guard decision logic validated' as result;
