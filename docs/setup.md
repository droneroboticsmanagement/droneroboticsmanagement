# Configuracion local y despliegue

## Requisitos

- Node.js 22 o superior
- npm
- Una cuenta de GitHub
- Un proyecto Supabase

## Conectar el proyecto Supabase

En **Connect** o **Project Settings → API** copia la Project URL y la clave **Publishable**. Connect entrega los datos para conectar clientes; no publica el sitio web. Esta aplicación está hecha con React y Vite, por eso las variables tienen que llamarse `VITE_...`, aunque la pantalla de Supabase sugiera `NEXT_PUBLIC_...` para proyectos Next.js:

| Variable usada por esta app | Valor de Supabase |
|---|---|
| `VITE_SUPABASE_URL` | Project URL |
| `VITE_SUPABASE_PUBLISHABLE_KEY` | Publishable key |

La clave Publishable se usa en el navegador y no es la `service_role`. No uses ni publiques la `service_role`.

## Aplicar las migraciones en SQL Editor

Antes de iniciar, confirma que estás en el proyecto nuevo de Drone Robotics. Deshabilita el registro público en **Authentication → Sign In / Providers → Email**. Luego abre **SQL Editor → New query**, abre el archivo indicado en el repositorio, copia todo su contenido, pégalo en el editor y presiona **Run**. Hazlo con **un solo archivo por consulta** y espera a que termine sin error antes de continuar con el siguiente.

Como el proyecto está vacío, ejecuta estos 18 archivos **en este orden** y solo una vez:

1. `supabase/migrations/20261125130000_initial_schema.sql`
2. `supabase/migrations/20261125134500_maintenance_workflows.sql`
3. `supabase/migrations/20261125143000_inventory_workflows.sql`
4. `supabase/migrations/20261125150000_asset_profile_editing.sql`
5. `supabase/migrations/20261125153000_maintenance_inventory_integration.sql`
6. `supabase/migrations/20261125154500_maintenance_alerts.sql`
7. `supabase/migrations/20261125160000_asset_assignment_workflows.sql`
8. `supabase/migrations/20261125161000_pilot_management.sql`
9. `supabase/migrations/20261125162000_inventory_minimum_stock.sql`
10. `supabase/migrations/20261125163000_private_document_attachments.sql`
11. `supabase/migrations/20261125164000_reporting_access.sql`
12. `supabase/migrations/20261125165000_maintenance_reporting_access.sql`
13. `supabase/migrations/20261125170000_user_management.sql`
14. `supabase/migrations/20261127130000_farm_flight_and_pilot_workflows.sql`
15. `supabase/migrations/20261127140000_allow_completed_operation_edits.sql`
16. `supabase/migrations/20261127150000_delete_operations.sql`
17. `supabase/migrations/20261130130000_viewer_role.sql`
18. `supabase/migrations/20261207120000_asset_deletion_workflow.sql`

Si una consulta falla, detente y conserva el mensaje de error; no sigas con las siguientes ni vuelvas a ejecutar a ciegas las anteriores. Si alguna ya se aplicó, no la repitas: el SQL Editor no registra automáticamente el historial de migraciones de la CLI.

La migración 18 habilita la eliminación definitiva de activos desde la pantalla Activos.
La acción también elimina su historial asociado; las operaciones que incluyan otros
activos se conservan sin el activo eliminado. Los movimientos de inventario se conservan
para no alterar existencias, pero se desvinculan del activo. El historial de auditoría es
inmutable y conserva los eventos registrados.
Si ya aplicaste las migraciones anteriores, ejecuta únicamente este archivo nuevo en SQL
Editor; no vuelvas a ejecutar las migraciones previas.

## Crear la cuenta administradora inicial

Después de aplicar todas las migraciones, ve a **Authentication → Users → Add user → Send an invite** e invita tu correo. No habilites el registro público. En **Authentication → URL Configuration**, configura el **Site URL** y las **Redirect URLs** como se indica más abajo antes de probar el enlace del correo.

Luego copia el UUID de tu usuario desde **Authentication → Users** y ejecuta esta consulta, reemplazando el marcador:

```sql
insert into public.memberships (org_id, user_id, role_id)
select
  'c148841e-76e7-4ee2-b514-1ca7ce9836ad'::uuid,
  'REEMPLAZAR_POR_UUID_DEL_USUARIO'::uuid,
  r.id
from public.roles r
where r.org_id = 'c148841e-76e7-4ee2-b514-1ca7ce9836ad'::uuid
  and r.code = 'system_admin'
on conflict (org_id, user_id) do nothing;
```

La cuenta queda como administradora técnica. Para que las invitaciones posteriores desde
la aplicación funcionen, despliega la función de Supabase una sola vez. En los comandos,
usa el Project Ref de la URL del proyecto Supabase. Esto es independiente de ejecutar SQL Editor:

```powershell
npx supabase login
npx supabase link --project-ref TU_PROJECT_REF
npx supabase secrets set APP_ORIGIN=https://droneroboticsmanagement.github.io
npx supabase functions deploy invite-organization-user
```

GitHub Pages no despliega funciones de Supabase. Si cambias el código de la función o
aparece “Failed to send a request to the Edge Function”, vuelve a ejecutar el comando de
despliegue desde la raíz del proyecto. Verifica que `APP_ORIGIN` coincida exactamente
con `https://droneroboticsmanagement.github.io` (sin la ruta `/droneroboticsmanagement/`) y que la función aparezca activa en Supabase → Edge Functions.

La función usa las variables administradas `SUPABASE_URL`, `SUPABASE_ANON_KEY` y
`SUPABASE_SERVICE_ROLE_KEY` del entorno Supabase. Nunca copies la clave `service_role` a
la aplicación, GitHub Pages o el repositorio. La cuenta invitada recibirá el correo de
Supabase Auth; configura SMTP de producción si no quieres depender del servicio de correo
limitado de prueba. En **Authentication → URL Configuration**, configura como **Site URL**
`https://droneroboticsmanagement.github.io/droneroboticsmanagement/` y agrega
`https://droneroboticsmanagement.github.io/droneroboticsmanagement/**` a **Redirect URLs**.
Puedes agregar `http://localhost:5173/**` a Redirect URLs para desarrollo, pero conserva
la URL de producción como Site URL. La invitación abre la app para que la persona cree su contraseña; desde el inicio
de sesión también puede solicitar por correo un enlace para crear o recuperar la
contraseña. Los enlaces vencidos o ya usados no se pueden reutilizar. Los usuarios
existentes también pueden agregarse a la organización desde la misma pantalla. Cada
miembro deberá completar su nombre visible antes de ser seleccionado como responsable en
una salida o devolución.

No hay una contraseña predeterminada. Si una invitación creada desde el panel de Supabase
abre el inicio de sesión en vez del formulario para crear contraseña, usa **Crear o
recuperar contraseña** en la pantalla de acceso, escribe el mismo correo y sigue el enlace
que recibas por email.

La creación de perfiles operativos no crea cuentas de autenticación ni otorga permisos:
las cuentas se invitan desde Supabase Auth y el rol se asigna en `memberships`.

La migración crea el tenant Drone Robotics, los roles y permisos iniciales, tipos de activo,
ubicaciones genéricas, Sky One y Sky Two, dos controles y seis baterías. No asigna
números de serie, valores, fechas, proveedores ni ubicación actual a los activos; el
estado inicial queda como **no verificado**.

Las asignaciones manuales requieren el permiso `operations.manage`. En Activos se puede
consultar el dron o responsable asociado y gestionar las asignaciones actuales; cada
liberación queda en el historial y no elimina el registro.

Las migraciones configuran tablas privadas, RLS, triggers de auditoría, reglas de
asignación, horas de vuelo, movimientos de inventario, flujos transaccionales de
mantenimiento y un bucket privado de archivos. La migración de inventario agrega
control individual de seriales, saldos por ubicación y funciones transaccionales para
crear artículos y registrar movimientos. La migración de fichas permite editar los
datos generales y técnicos permitidos desde la aplicación. La integración con
mantenimiento permite consultar cantidades disponibles y descontar repuestos al cerrar
una intervención. La migración de alertas calcula vencimientos por horas y calendario
con umbrales de proximidad de 10% del intervalo o 7 días. El mínimo de inventario se
configura por artículo; cuando la existencia total es igual o inferior a ese mínimo,
aparece una alerta en Inventario. El valor cero desactiva solo el umbral; los artículos
agotados se siguen mostrando como alerta. No ingreses datos reales hasta confirmar que
las migraciones aplicables terminaron correctamente.
Los adjuntos son privados, aceptan JPG, PNG, WebP y PDF de hasta 25 MB, y se consultan
mediante enlaces temporales autenticados desde la ficha del activo, el historial de
mantenimiento o el artículo de inventario.
El módulo Reportes ofrece el detalle de horas de vuelo por fechas, dron y finca y descarga
un CSV; también resume mantenimientos por fecha, estado, costo, activo y técnico. Requiere
`reports.read`.

## Instalacion local

```powershell
npm install
if (-not (Test-Path .env)) { Copy-Item .env.example .env }
npm run dev
```

Si aún no existe `.env`, copia `.env.example` y completa `VITE_SUPABASE_URL` con la
Project URL y `VITE_SUPABASE_PUBLISHABLE_KEY` con la Publishable key. No vuelvas a copiar
el archivo de ejemplo encima de un `.env` que ya configuraste. Estas son variables de
Vite: los nombres `NEXT_PUBLIC_SUPABASE_URL` y `NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY`
no los lee esta aplicación. `.env` está excluido de Git.

No agregues el valor `service_role` a ningún archivo del frontend ni a las variables
VITE de GitHub Actions.

## Variables

| Variable | Uso |
|---|---|
| `VITE_SUPABASE_URL` | URL pública del proyecto Supabase |
| `VITE_SUPABASE_PUBLISHABLE_KEY` | Clave Publishable pública del proyecto; protegida por RLS |

Sin estas variables, la aplicación mostrará una pantalla de configuración y no datos
ficticios.

## GitHub Pages

La configuración usa el subdirectorio `/droneroboticsmanagement/`. Si el repositorio cambia
de nombre, también debe actualizarse `base` en `vite.config.ts`.

La navegación usa HashRouter para evitar depender de rewrites en GitHub Pages.

Para que GitHub Actions construya la aplicación publicada, abre el repositorio en GitHub
y ve a **Settings → Secrets and variables → Actions → New repository secret**. Crea estos
dos secrets usando los valores que muestra Connect:

- `VITE_SUPABASE_URL`
- `VITE_SUPABASE_PUBLISHABLE_KEY`

La URL y la clave Publishable son valores de cliente; nunca uses la clave `service_role`
en esta aplicación.

### Despliegue

1. En GitHub, configura **Settings → Pages → Build and deployment → Source: GitHub Actions**.
2. Agrega los dos secrets anteriores.
3. Publica los cambios en la rama `main`.
4. El workflow construirá y desplegará el frontend en `https://droneroboticsmanagement.github.io/droneroboticsmanagement/`.

Supabase almacena la base de datos, autenticación, archivos y la función de invitaciones;
GitHub Pages aloja esta aplicación web. La sección **Connect** de Supabase entrega
credenciales de conexión, pero no publica el frontend.

## Respaldo y costos

Verifica límites y políticas vigentes de base de datos, almacenamiento, transferencia,
autenticación y Realtime antes de producción. Esta configuración no crea backups externos
automáticos. Define y prueba un proceso de exportación independiente antes de almacenar
información operativa real. Ninguna ampliación a un plan pago debe hacerse sin autorización.
