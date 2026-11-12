-- Ejecuta este script una vez en Supabase > SQL Editor.
-- Supabase Auth administra las contraseñas; password_hash queda NULL.
ALTER TABLE public.usuarios
  ADD COLUMN IF NOT EXISTS auth_user_id UUID UNIQUE
  REFERENCES auth.users(id) ON DELETE SET NULL;

ALTER TABLE public.usuarios
  ALTER COLUMN password_hash DROP NOT NULL;

ALTER TABLE public.usuarios
  ADD COLUMN IF NOT EXISTS ciudad TEXT,
  ADD COLUMN IF NOT EXISTS acceso_prioritario BOOLEAN NOT NULL DEFAULT TRUE;

-- Vincula filas de prueba que ya correspondan a una cuenta creada en Auth.
UPDATE public.usuarios AS perfil
SET auth_user_id = cuenta.id,
    password_hash = NULL
FROM auth.users AS cuenta
WHERE perfil.email = cuenta.email
  AND perfil.auth_user_id IS NULL;

-- Crea el perfil automáticamente, incluso cuando la app requiera confirmar
-- el correo antes de iniciar sesión. Si ya había un perfil con ese email,
-- lo vincula y conserva su id y las relaciones existentes.
CREATE OR REPLACE FUNCTION public.handle_new_eventseek_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  INSERT INTO public.usuarios (
    auth_user_id, nombre, email, password_hash, ciudad, acceso_prioritario
  )
  VALUES (
    NEW.id,
    COALESCE(NEW.raw_user_meta_data ->> 'full_name', 'Usuario'),
    NEW.email,
    NULL,
    NEW.raw_user_meta_data ->> 'city',
    CASE
      WHEN NEW.raw_user_meta_data ->> 'priority_access' IN ('true', 'false')
        THEN (NEW.raw_user_meta_data ->> 'priority_access')::boolean
      ELSE TRUE
    END
  )
  ON CONFLICT (email) DO UPDATE
    SET auth_user_id = EXCLUDED.auth_user_id,
        nombre = EXCLUDED.nombre,
        password_hash = NULL,
        ciudad = EXCLUDED.ciudad,
        acceso_prioritario = EXCLUDED.acceso_prioritario
    WHERE public.usuarios.auth_user_id IS NULL;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS on_auth_user_created_eventseek ON auth.users;
CREATE TRIGGER on_auth_user_created_eventseek
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.handle_new_eventseek_user();

-- Perfiles: cada usuario autenticado solo puede leer su perfil.
ALTER TABLE public.usuarios ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Usuario lee su perfil" ON public.usuarios;
CREATE POLICY "Usuario lee su perfil"
  ON public.usuarios FOR SELECT TO authenticated
  USING (auth_user_id = (SELECT auth.uid()));

-- Cada usuario edita su perfil, pero solo nombre, ciudad y acceso prioritario
-- (no puede cambiar su email ni a qué cuenta de Auth está vinculado).
DROP POLICY IF EXISTS "Usuario actualiza su perfil" ON public.usuarios;
CREATE POLICY "Usuario actualiza su perfil"
  ON public.usuarios FOR UPDATE TO authenticated
  USING (auth_user_id = (SELECT auth.uid()))
  WITH CHECK (auth_user_id = (SELECT auth.uid()));
REVOKE UPDATE ON public.usuarios FROM anon, authenticated;
GRANT UPDATE (nombre, ciudad, acceso_prioritario)
  ON public.usuarios TO authenticated;

-- El catálogo de categorías es público para los filtros de la app.
ALTER TABLE public.categorias ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Cualquiera puede leer categorías" ON public.categorias;
CREATE POLICY "Cualquiera puede leer categorías"
  ON public.categorias FOR SELECT
  USING (true);

-- La app solo muestra eventos publicados; Home filtra los que no han terminado.
ALTER TABLE public.eventos ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Cualquiera puede ver eventos publicados" ON public.eventos;
CREATE POLICY "Cualquiera puede ver eventos publicados"
  ON public.eventos FOR SELECT
  USING (estado = 'publicado');

-- Por ahora cualquier usuario con sesión publica eventos, siempre a su nombre.
-- shortcut: sin verificación; cuando se exija, borra esta política y
-- descomenta "Usuario verificado crea eventos" de abajo.
DROP POLICY IF EXISTS "Usuario verificado crea eventos" ON public.eventos;
DROP POLICY IF EXISTS "Usuario crea sus eventos" ON public.eventos;
CREATE POLICY "Usuario crea sus eventos"
  ON public.eventos FOR INSERT TO authenticated
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.usuarios AS u
      WHERE u.auth_user_id = (SELECT auth.uid())
        AND u.id = creador_id
    )
  );

-- CREATE POLICY "Usuario verificado crea eventos"
--   ON public.eventos FOR INSERT TO authenticated
--   WITH CHECK (
--     EXISTS (
--       SELECT 1
--       FROM public.usuarios AS u
--       JOIN public.verificaciones AS v ON v.usuario_id = u.id
--       WHERE u.auth_user_id = (SELECT auth.uid())
--         AND u.id = creador_id
--         AND v.estado = 'aprobada'
--     )
--   );

DROP POLICY IF EXISTS "Creador actualiza sus eventos" ON public.eventos;
CREATE POLICY "Creador actualiza sus eventos"
  ON public.eventos FOR UPDATE TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.usuarios AS u
      WHERE u.id = eventos.creador_id
        AND u.auth_user_id = (SELECT auth.uid())
    )
  )
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.usuarios AS u
      WHERE u.id = eventos.creador_id
        AND u.auth_user_id = (SELECT auth.uid())
    )
  );

-- El usuario puede consultar únicamente su propia verificación.
ALTER TABLE public.verificaciones ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Usuario lee su verificacion" ON public.verificaciones;
CREATE POLICY "Usuario lee su verificacion"
  ON public.verificaciones FOR SELECT TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.usuarios AS u
      WHERE u.id = verificaciones.usuario_id
        AND u.auth_user_id = (SELECT auth.uid())
    )
  );

-- Cada persona administra sus registros de asistencia.
ALTER TABLE public.asistencias ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Usuario administra su asistencia" ON public.asistencias;
CREATE POLICY "Usuario administra su asistencia"
  ON public.asistencias FOR ALL TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.usuarios AS u
      WHERE u.id = asistencias.usuario_id
        AND u.auth_user_id = (SELECT auth.uid())
    )
  )
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.usuarios AS u
      WHERE u.id = asistencias.usuario_id
        AND u.auth_user_id = (SELECT auth.uid())
    )
  );

-- Solo se muestran destacados dentro de su periodo activo.
ALTER TABLE public.eventos_destacados ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Cualquiera puede ver destacados activos" ON public.eventos_destacados;
CREATE POLICY "Cualquiera puede ver destacados activos"
  ON public.eventos_destacados FOR SELECT
  USING (desde <= NOW() AND (hasta IS NULL OR hasta > NOW()));
