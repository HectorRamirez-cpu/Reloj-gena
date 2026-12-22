-- schema.sql: tablas, permisos y validación de checadas (Supabase / Postgres).
-- Regla principal: el teléfono NO decide si una entrada es válida; lo decide el servidor.

create table perfiles (
  id uuid primary key references auth.users on delete cascade,
  rol text not null default 'chofer' check (rol in ('chofer', 'admin')),
  nombre text, apellidos text, unidad text, placa text, modelo text,
  num_empleado text, rfc text, -- los captura el administrador, no el chofer
  asignacion text check (asignacion in ('Temporal', 'Permanente', 'Préstamo')),
  area text -- área a la que corresponde el chofer
);

create table geocercas (
  id uuid primary key default gen_random_uuid(),
  nombre text not null,
  lat double precision not null,
  lng double precision not null,
  radio_m double precision not null check (radio_m between 20 and 5000),
  activa boolean not null default true
);

create table checadas (
  id uuid primary key default gen_random_uuid(),
  chofer_id uuid not null references perfiles (id),
  tipo text not null check (tipo in ('entrada', 'salida', 'parada', 'destino', 'regreso')),
  fecha_hora timestamptz not null default now(), -- hora del servidor, no del teléfono
  lat double precision not null,
  lng double precision not null,
  precision_m double precision,
  ubicacion_falsa boolean not null default false,
  geocerca_id uuid references geocercas (id),
  motivo text,
  cliente text, -- nombre del cliente (solo en destinos)
  unidad text, placa text, modelo text, -- unidad que traía el chofer al momento de la checada
  siguiente text, -- a dónde sigue después del regreso (opcional)
  rumbo text check (rumbo in ('otro_cliente', 'punto_partida', 'llegada_base')), -- solo en regresos
  cancelada boolean not null default false, -- anulada por el administrador; los reportes deben excluirla
  fin_parada timestamptz, -- cuando el vehículo sale del radio de 30 m de la parada
  duracion_s integer,
  check (tipo <> 'parada' or length(trim(coalesce(motivo, ''))) > 0),
  check (tipo <> 'destino' or length(trim(coalesce(cliente, ''))) > 0)
);

create function es_admin() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from perfiles where id = auth.uid() and rol = 'admin');
$$;

alter table perfiles enable row level security;
alter table geocercas enable row level security;
alter table checadas enable row level security;

create policy perfil_ver on perfiles for select using (id = auth.uid() or es_admin());
create policy perfil_editar on perfiles for update
  using (id = auth.uid()) with check (id = auth.uid());

-- Solo el administrador ve y modifica geocercas. El chofer ni siquiera puede leerlas.
create policy geocercas_admin on geocercas for all
  using (es_admin()) with check (es_admin());

-- Cada chofer ve sus checadas; el administrador ve todas. Nadie escribe directo.
create policy checadas_ver on checadas for select
  using (chofer_id = auth.uid() or es_admin());
revoke insert, update, delete on checadas from anon, authenticated;

-- El chofer no puede cambiarse el rol: solo puede editar estas columnas.
revoke update on perfiles from anon, authenticated;
grant update (nombre, apellidos, unidad, placa, modelo, asignacion, area) on perfiles to authenticated;

create function distancia_m(lat1 float8, lng1 float8, lat2 float8, lng2 float8)
returns float8 language sql immutable as $$
  select 2 * 6371000 * asin(sqrt(
    power(sin(radians(lat2 - lat1) / 2), 2) +
    cos(radians(lat1)) * cos(radians(lat2)) * power(sin(radians(lng2 - lng1) / 2), 2)));
$$;

-- Única vía para registrar una checada. La app solo envía su ubicación.
create function registrar_checada(
  p_tipo text, p_lat float8, p_lng float8,
  p_precision float8, p_falsa boolean, p_motivo text default null,
  p_cliente text default null,
  p_siguiente text default null,
  p_rumbo text default null
) returns uuid
language plpgsql security definer set search_path = public as $$
declare
  g geocercas;
  u text;
  pl text;
  m text;
  nueva uuid;
begin
  if auth.uid() is null then raise exception 'Sesión requerida'; end if;
  if p_tipo not in ('entrada', 'salida', 'parada', 'destino', 'regreso') then
    raise exception 'Tipo de checada no válido';
  end if;

  -- La secuencia de botones se valida en el servidor (ver tipos_permitidos).
  if not (p_tipo = any (tipos_permitidos())) then
    raise exception 'Esa checada no está permitida en este momento';
  end if;
  if p_tipo = 'regreso' and p_rumbo is null then
    raise exception 'Indica si sigues con otro cliente o regresas al punto de partida';
  end if;

  if p_tipo = 'entrada' then
    if p_falsa then
      raise exception 'Ubicación falsa detectada: entrada rechazada';
    end if;
    if p_precision is null or p_precision > 50 then
      raise exception 'Precisión de GPS insuficiente: entrada rechazada';
    end if;
    select * into g from geocercas
      where activa and distancia_m(lat, lng, p_lat, p_lng) <= radio_m
      order by distancia_m(lat, lng, p_lat, p_lng) limit 1;
    if not found then
      raise exception 'Fuera de una geocerca autorizada: entrada rechazada';
    end if;
  end if;

  select unidad, placa, modelo into u, pl, m from perfiles where id = auth.uid();

  -- Cualquier checada nueva cierra la parada que siga abierta.
  update checadas set fin_parada = now(),
    duracion_s = extract(epoch from now() - fecha_hora)::int
    where chofer_id = auth.uid() and tipo = 'parada' and fin_parada is null;

  insert into checadas (chofer_id, tipo, lat, lng, precision_m, ubicacion_falsa, geocerca_id, motivo, cliente, siguiente, unidad, placa, modelo, rumbo)
  values (auth.uid(), p_tipo, p_lat, p_lng, p_precision, p_falsa, g.id, p_motivo, p_cliente, p_siguiente, u, pl, m, p_rumbo)
  returning id into nueva;
  return nueva;
end $$;

revoke all on function registrar_checada from public;
grant execute on function registrar_checada to authenticated;

-- La geocerca temporal de 30 m no se guarda: vive en el teléfono mientras dura la parada
-- y el servidor la reconstruye con las coordenadas de la parada para validar la salida.
create function cerrar_parada(p_id uuid, p_lat float8, p_lng float8) returns void
language plpgsql security definer set search_path = public as $$
declare c checadas;
begin
  select * into c from checadas
    where id = p_id and chofer_id = auth.uid() and tipo = 'parada' and fin_parada is null;
  if not found then raise exception 'Parada no encontrada o ya cerrada'; end if;
  if distancia_m(c.lat, c.lng, p_lat, p_lng) <= 30 then
    raise exception 'El vehículo sigue dentro del radio de la parada';
  end if;
  update checadas set fin_parada = now(),
    duracion_s = extract(epoch from now() - c.fecha_hora)::int
    where id = p_id;
end $$;

revoke all on function cerrar_parada from public;
grant execute on function cerrar_parada to authenticated;

-- ===== Rutas, recorridos y desvíos =====
create table rutas (
  id uuid primary key default gen_random_uuid(),
  nombre text not null,
  puntos jsonb not null, -- [[lat, lng], ...]
  creada timestamptz not null default now()
);

create table asignaciones_ruta (
  id uuid primary key default gen_random_uuid(),
  ruta_id uuid not null references rutas (id) on delete cascade,
  chofer_id uuid not null references perfiles (id),
  fecha date not null,
  fuera_consecutivas int not null default 0
);

-- Puntos del recorrido de cada chofer (de la entrada al destino).
create table recorridos (
  id bigint generated always as identity primary key,
  chofer_id uuid not null references perfiles (id),
  fecha_hora timestamptz not null default now(),
  lat double precision not null,
  lng double precision not null
);

create table alertas (
  id uuid primary key default gen_random_uuid(),
  chofer_id uuid not null references perfiles (id),
  ruta_id uuid references rutas (id),
  tipo text not null default 'desvio',
  fecha_hora timestamptz not null default now(),
  lat double precision,
  lng double precision,
  atendida boolean not null default false
);

alter table rutas enable row level security;
alter table asignaciones_ruta enable row level security;
alter table recorridos enable row level security;
alter table alertas enable row level security;

create policy rutas_admin on rutas for all using (es_admin()) with check (es_admin());
create policy asig_admin on asignaciones_ruta for all using (es_admin()) with check (es_admin());
create policy asig_propia on asignaciones_ruta for select using (chofer_id = auth.uid());
create policy recorridos_ver on recorridos for select using (chofer_id = auth.uid() or es_admin());
create policy alertas_admin on alertas for all using (es_admin()) with check (es_admin());
revoke insert, update, delete on recorridos from anon, authenticated;

-- Para que el monitor reciba las alertas al instante (Supabase Realtime):
alter publication supabase_realtime add table alertas;

-- Distancia en metros de un punto a la ruta (aproximación válida para tramos cortos).
create function distancia_a_ruta_m(p_puntos jsonb, p_lat float8, p_lng float8)
returns float8 language plpgsql immutable as $$
declare
  i int; mejor float8 := 1e12; d float8; t float8; l2 float8;
  k float8 := cos(radians(p_lat));
  ex float8; ey float8; fx float8; fy float8;
begin
  for i in 0 .. jsonb_array_length(p_puntos) - 2 loop
    ex := ((p_puntos -> i ->> 1)::float8 - p_lng) * 111320 * k;
    ey := ((p_puntos -> i ->> 0)::float8 - p_lat) * 110540;
    fx := ((p_puntos -> (i + 1) ->> 1)::float8 - p_lng) * 111320 * k;
    fy := ((p_puntos -> (i + 1) ->> 0)::float8 - p_lat) * 110540;
    l2 := (fx - ex) ^ 2 + (fy - ey) ^ 2;
    t := case when l2 = 0 then 0
         else greatest(0, least(1, -(ex * (fx - ex) + ey * (fy - ey)) / l2)) end;
    d := sqrt((ex + t * (fx - ex)) ^ 2 + (ey + t * (fy - ey)) ^ 2);
    if d < mejor then mejor := d; end if;
  end loop;
  return mejor;
end $$;

-- La app envía aquí cada punto del recorrido. Devuelve true si hay desvío confirmado
-- (3 lecturas seguidas a más de 100 m de la ruta asignada para hoy) y crea la alerta una sola vez.
create function registrar_punto(p_lat float8, p_lng float8) returns boolean
language plpgsql security definer set search_path = public as $$
declare a asignaciones_ruta; r rutas; fuera boolean; n int;
begin
  if auth.uid() is null then raise exception 'Sesión requerida'; end if;
  insert into recorridos (chofer_id, lat, lng) values (auth.uid(), p_lat, p_lng);

  select * into a from asignaciones_ruta
    where chofer_id = auth.uid() and fecha = current_date limit 1;
  if not found then return false; end if;
  select * into r from rutas where id = a.ruta_id;

  fuera := distancia_a_ruta_m(r.puntos, p_lat, p_lng) > 100;
  update asignaciones_ruta
    set fuera_consecutivas = case when fuera then fuera_consecutivas + 1 else 0 end
    where id = a.id returning fuera_consecutivas into n;

  if fuera and n = 3 then
    insert into alertas (chofer_id, ruta_id, lat, lng) values (auth.uid(), r.id, p_lat, p_lng);
  end if;
  return fuera and n >= 3;
end $$;

-- El administrador guarda un recorrido ya hecho como ruta reutilizable.
create function guardar_ruta_desde_recorrido(
  p_chofer uuid, p_desde timestamptz, p_hasta timestamptz, p_nombre text
) returns uuid
language plpgsql security definer set search_path = public as $$
declare nueva uuid;
begin
  if not es_admin() then raise exception 'Solo el administrador puede guardar rutas'; end if;
  insert into rutas (nombre, puntos)
    select p_nombre, jsonb_agg(jsonb_build_array(lat, lng) order by fecha_hora)
    from recorridos
    where chofer_id = p_chofer and fecha_hora between p_desde and p_hasta
    having count(*) >= 2
    returning id into nueva;
  if nueva is null then raise exception 'No hay suficientes puntos en ese recorrido'; end if;
  return nueva;
end $$;

revoke all on function registrar_punto from public;
revoke all on function guardar_ruta_desde_recorrido from public;
grant execute on function registrar_punto to authenticated;
grant execute on function guardar_ruta_desde_recorrido to authenticated;

-- El administrador captura el RFC y el número de empleado (el chofer no puede cambiarlos:
-- su permiso de edición solo cubre nombre, apellidos, unidad, modelo, asignación y área).
create function actualizar_datos_empleado(p_id uuid, p_num text, p_rfc text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not es_admin() then raise exception 'Solo el administrador puede cambiar estos datos'; end if;
  update perfiles set num_empleado = p_num, rfc = p_rfc where id = p_id;
end $$;

revoke all on function actualizar_datos_empleado from public;
grant execute on function actualizar_datos_empleado to authenticated;

-- Qué checadas puede registrar el chofer ahora, según lo que ya registró hoy (hora de México).
-- La app usa este mismo resultado para habilitar o deshabilitar sus botones.
--   inicio: entrada | ruta: parada, destino | cliente: parada, destino, regreso
--   base_camino (va a su punto de partida): parada, regreso | base (ya llegó): parada, salida
create function tipos_permitidos() returns text[]
language plpgsql stable security definer set search_path = public as $$
declare e record; estado text := 'inicio';
begin
  if auth.uid() is null then return '{}'::text[]; end if;
  -- Con una solicitud de cancelación pendiente, el chofer espera la respuesta del administrador.
  if exists (select 1 from solicitudes where chofer_id = auth.uid() and estado = 'pendiente') then
    return '{}'::text[];
  end if;
  for e in
    select tipo, rumbo from checadas
    where chofer_id = auth.uid() and tipo <> 'parada' and not cancelada
      and (fecha_hora at time zone 'America/Mexico_City')::date
        = (now() at time zone 'America/Mexico_City')::date
    order by fecha_hora
  loop
    if e.tipo = 'entrada' then estado := 'ruta';
    elsif e.tipo = 'destino' then estado := 'cliente';
    elsif e.tipo = 'salida' then estado := 'fin';
    elsif e.tipo = 'regreso' then
      estado := case e.rumbo when 'otro_cliente' then 'ruta'
                             when 'punto_partida' then 'base_camino' else 'base' end;
    end if;
  end loop;
  return case estado
    when 'inicio' then array['entrada']
    when 'ruta' then array['parada', 'destino']
    when 'cliente' then array['parada', 'destino', 'regreso']
    when 'base_camino' then array['parada', 'regreso']
    when 'base' then array['parada', 'salida']
    else '{}'::text[] end;
end $$;

revoke all on function tipos_permitidos from public;
grant execute on function tipos_permitidos to authenticated;

-- ===== Cancelar una entrada registrada por error =====
create table solicitudes (
  id uuid primary key default gen_random_uuid(),
  chofer_id uuid not null references perfiles (id),
  checada_id uuid not null references checadas (id),
  motivo text not null check (length(trim(motivo)) > 0),
  estado text not null default 'pendiente' check (estado in ('pendiente', 'aprobada', 'rechazada')),
  creada timestamptz not null default now(),
  resuelta timestamptz,
  resuelta_por uuid references perfiles (id)
);

alter table solicitudes enable row level security;
create policy solicitudes_ver on solicitudes for select
  using (chofer_id = auth.uid() or es_admin());
revoke insert, update, delete on solicitudes from anon, authenticated;
alter publication supabase_realtime add table solicitudes;

-- El chofer pide ayuda: solo si su entrada de hoy no tiene destinos, regresos ni salida después.
create function pedir_cancelar_entrada(p_motivo text) returns uuid
language plpgsql security definer set search_path = public as $$
declare c checadas; nueva uuid;
begin
  if auth.uid() is null then raise exception 'Sesión requerida'; end if;
  select * into c from checadas
    where chofer_id = auth.uid() and tipo = 'entrada' and not cancelada
      and (fecha_hora at time zone 'America/Mexico_City')::date
        = (now() at time zone 'America/Mexico_City')::date
    order by fecha_hora desc limit 1;
  if not found then raise exception 'No hay una entrada para cancelar'; end if;
  if exists (select 1 from checadas where chofer_id = auth.uid() and not cancelada
             and fecha_hora > c.fecha_hora and tipo in ('destino', 'regreso', 'salida')) then
    raise exception 'La entrada ya no se puede cancelar: hay un destino registrado';
  end if;
  if exists (select 1 from solicitudes where checada_id = c.id and estado = 'pendiente') then
    raise exception 'Ya hay una solicitud pendiente';
  end if;
  insert into solicitudes (chofer_id, checada_id, motivo)
    values (auth.uid(), c.id, p_motivo) returning id into nueva;
  return nueva;
end $$;

-- El administrador aprueba o rechaza. Al aprobar se anulan la entrada y las paradas posteriores.
create function resolver_solicitud(p_id uuid, p_aprobar boolean) returns void
language plpgsql security definer set search_path = public as $$
declare s solicitudes; c checadas;
begin
  if not es_admin() then raise exception 'Solo el administrador puede resolver solicitudes'; end if;
  select * into s from solicitudes where id = p_id and estado = 'pendiente';
  if not found then raise exception 'Solicitud no encontrada o ya resuelta'; end if;
  if p_aprobar then
    select * into c from checadas where id = s.checada_id;
    if exists (select 1 from checadas where chofer_id = s.chofer_id and not cancelada
               and fecha_hora > c.fecha_hora and tipo in ('destino', 'regreso', 'salida')) then
      raise exception 'Ya no se puede cancelar: el chofer registró un destino';
    end if;
    update checadas set cancelada = true
      where chofer_id = s.chofer_id and not cancelada
        and fecha_hora >= c.fecha_hora and tipo in ('entrada', 'parada');
  end if;
  update solicitudes
    set estado = case when p_aprobar then 'aprobada' else 'rechazada' end,
        resuelta = now(), resuelta_por = auth.uid()
    where id = p_id;
end $$;

revoke all on function pedir_cancelar_entrada from public;
revoke all on function resolver_solicitud from public;
grant execute on function pedir_cancelar_entrada to authenticated;
grant execute on function resolver_solicitud to authenticated;
