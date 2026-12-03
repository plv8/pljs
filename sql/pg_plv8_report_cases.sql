-- Cases from a security report against plv8 3.2.5, checked against pljs.  Each
-- crashed a plv8 backend (or produced bad output); none may take the backend
-- down here.  The test passing at all means the backend survived every one.

-- 1) Out-of-range argument numbers on the window accessors raise an error.
CREATE FUNCTION wr_cur(x int, n int) RETURNS int AS $$
  var w = pljs.get_window_object();
  return w.get_func_arg_current(n);
$$ LANGUAGE pljs WINDOW;
CREATE FUNCTION wr_part(x int, n int) RETURNS int AS $$
  var w = pljs.get_window_object();
  return w.get_func_arg_in_partition(n, 0, w.SEEK_CURRENT, false);
$$ LANGUAGE pljs WINDOW;
CREATE FUNCTION wr_frame(x int, n int) RETURNS int AS $$
  var w = pljs.get_window_object();
  return w.get_func_arg_in_frame(n, 0, w.SEEK_CURRENT, false);
$$ LANGUAGE pljs WINDOW;

SELECT i, wr_cur(i, 0) OVER () FROM generate_series(1,3) i;
SELECT i, wr_cur(i, 100000) OVER () FROM generate_series(1,3) i;
SELECT i, wr_cur(i, -1) OVER () FROM generate_series(1,3) i;
SELECT i, wr_cur(i, 2) OVER () FROM generate_series(1,3) i;
SELECT i, wr_part(i, 100000) OVER () FROM generate_series(1,3) i;
SELECT i, wr_part(i, -1) OVER () FROM generate_series(1,3) i;
SELECT i, wr_frame(i, 100000) OVER () FROM generate_series(1,3) i;
SELECT i, wr_frame(i, -1) OVER () FROM generate_series(1,3) i;

-- 2) A large jsonb string is converted without exhausting the stack.
CREATE FUNCTION wr_big(j jsonb) RETURNS int AS $$ return j.k.length; $$ LANGUAGE pljs;
SELECT wr_big(jsonb_build_object('k', repeat('a', 1000000)));
SELECT wr_big(jsonb_build_object('k', repeat('a', 64000000)));

-- 3) Plan and cursor methods called with the wrong receiver.
DO $$ var p = pljs.prepare('select 1'); p.execute.call({}); $$ LANGUAGE pljs;
DO $$ var p = pljs.prepare('select 1'); var c = p.cursor(); c.close.call({}); $$ LANGUAGE pljs;
DO $$ var p = pljs.prepare('select 1'); var c = p.cursor(); c.fetch.call({}); $$ LANGUAGE pljs;
DO $$ var p = pljs.prepare('select 1'); pljs.return_next.call(p, 1); $$ LANGUAGE pljs;
DO $$ var p = pljs.prepare('select 1'); var c = p.cursor(); p.free.call(c); $$ LANGUAGE pljs;
DO $$ var p = pljs.prepare('select 1'); var c = p.cursor(); p.execute.call(c); $$ LANGUAGE pljs;
DO $$ var p = pljs.prepare('select 1'); var c = p.cursor(); p.cursor.call(c); $$ LANGUAGE pljs;

-- 4) A Float64Array is not silently reinterpreted as bytea.
CREATE FUNCTION wr_f64() RETURNS bytea AS $$ return new Float64Array(1); $$ LANGUAGE pljs;
SELECT length(wr_f64());

-- 5) Dates before 1970 and at the extremes serialize as valid ISO strings.
CREATE FUNCTION wr_date(ms float8) RETURNS jsonb AS $$ return {d: new Date(ms)}; $$ LANGUAGE pljs;
SELECT wr_date(1500::float8), wr_date(-1500::float8), wr_date(-8.64e15::float8), wr_date(8.64e15::float8);
