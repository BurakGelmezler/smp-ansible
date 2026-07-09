-- =============================================================================
-- SMP aylik partition bakim fonksiyonlari (public sema, range-partitioned tablolar)
--
-- Kok baglam: campaign DB'lerindeki partition pencereleri y2027m01'de bitiyordu
-- ve otomatik uzatma yoktu (pg_partman kurulu degil: partman.part_config bos,
-- BGW yok). 2026-07-09'da 4 ortama (dev/uat/zrh/prod) manuel kuruldu; bu dosya
-- o kurulumun codify'i. partition_maintenance.sh her calismada bu dosyayi
-- `psql -f` ile uygular (CREATE OR REPLACE → idempotent, restore sonrasi
-- kendini onarir).
--
-- ensure_monthly_partitions(N): public semadaki tum range-partitioned
--   parent'lara onumuzdeki N ayin aylik partition'larini `_yYYYYmMM`
--   adlandirmasiyla acar. Mevcut pencereyle cakisan ay atlanir (covered check).
-- ensure_default_partitions(): her range-partitioned parent'a `_default`
--   partition acar — pencere kacarsa insert hatasi yerine veri default'a
--   duser (alarm: smp_pg_default_partition_rows > 0).
-- =============================================================================

CREATE OR REPLACE FUNCTION public.ensure_monthly_partitions(p_months_ahead integer DEFAULT 6)
 RETURNS TABLE(created text)
 LANGUAGE plpgsql
AS $function$
DECLARE
  parent record; m int; mstart timestamp; mend timestamp; pname text; covered boolean;
BEGIN
  FOR parent IN
    SELECT c.oid, c.relname FROM pg_class c
    JOIN pg_partitioned_table pt ON pt.partrelid = c.oid
    WHERE c.relkind = 'p' AND c.relnamespace = 'public'::regnamespace
      AND pt.partstrat = 'r'
  LOOP
    FOR m IN 0..p_months_ahead LOOP
      mstart := date_trunc('month', now()) + make_interval(months => m);
      mend   := mstart + interval '1 month';
      pname  := parent.relname || '_y' || to_char(mstart, 'YYYY') || 'm' || to_char(mstart, 'MM');
      BEGIN
        SELECT EXISTS (
          SELECT 1 FROM pg_inherits i JOIN pg_class ch ON ch.oid = i.inhrelid
          WHERE i.inhparent = parent.oid
            AND pg_get_expr(ch.relpartbound, ch.oid) LIKE 'FOR VALUES%'
            AND (substring(pg_get_expr(ch.relpartbound, ch.oid) from 'FROM \(''([^'']+)'''))::timestamp <= mstart
            AND (substring(pg_get_expr(ch.relpartbound, ch.oid) from 'TO \(''([^'']+)'''))::timestamp   >  mstart
        ) INTO covered;
        IF NOT covered THEN
          EXECUTE format(
            'CREATE TABLE IF NOT EXISTS public.%I PARTITION OF public.%I FOR VALUES FROM (%L) TO (%L)',
            pname, parent.relname, mstart::date, mend::date);
          created := pname; RETURN NEXT;
        END IF;
      EXCEPTION WHEN others THEN
        RAISE WARNING 'ensure_monthly_partitions: % olusturulamadi: %', pname, SQLERRM;
      END;
    END LOOP;
  END LOOP;
END $function$;

CREATE OR REPLACE FUNCTION public.ensure_default_partitions()
 RETURNS TABLE(created text)
 LANGUAGE plpgsql
AS $function$
DECLARE
  parent record; pname text; has_default boolean;
BEGIN
  FOR parent IN
    SELECT c.oid, c.relname FROM pg_class c
    JOIN pg_partitioned_table pt ON pt.partrelid = c.oid
    WHERE c.relkind = 'p' AND c.relnamespace = 'public'::regnamespace
      AND pt.partstrat = 'r'
  LOOP
    SELECT EXISTS (
      SELECT 1 FROM pg_inherits i JOIN pg_class ch ON ch.oid = i.inhrelid
      WHERE i.inhparent = parent.oid
        AND pg_get_expr(ch.relpartbound, ch.oid) = 'DEFAULT'
    ) INTO has_default;
    IF NOT has_default THEN
      pname := parent.relname || '_default';
      BEGIN
        EXECUTE format(
          'CREATE TABLE IF NOT EXISTS public.%I PARTITION OF public.%I DEFAULT',
          pname, parent.relname);
        created := pname; RETURN NEXT;
      EXCEPTION WHEN others THEN
        RAISE WARNING 'ensure_default_partitions: % olusturulamadi: %', pname, SQLERRM;
      END;
    END IF;
  END LOOP;
END $function$;
