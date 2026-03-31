# Ejercicio 1 — Auditoría inicial y análisis de diseño

## 1. Diagrama de componentes

```
┌─────────────────────────────────────────────────────────────┐
│                        CLIENTE                              │
│              (Navegador / Herramienta HTTP)                  │
└──────────────────────┬──────────────────────────────────────┘
                       │ HTTP (puerto 5050)
                       ▼
┌─────────────────────────────────────────────────────────────┐
│                    TORNADO HTTP SERVER                       │
│              (WSGIContainer envolviendo Flask)               │
└──────────────────────┬──────────────────────────────────────┘
                       │
                       ▼
┌─────────────────────────────────────────────────────────────┐
│                  FLASK APPLICATION (app.py)                  │
│                                                             │
│  ┌────────────┐  ┌──────────────┐  ┌────────────────────┐  │
│  │  Endpoints  │  │ Autenticación│  │  Manejo de archivos│  │
│  │  públicos   │  │  JWT + Login │  │  (uploads YAML/    │  │
│  │  /, /search │  │  /login      │  │   DOCX)            │  │
│  │  /register  │  │  /fetch      │  │  /xxe_uploader     │  │
│  │  /get/<id>  │  │  /get/<id>   │  │  /yaml_hammer      │  │
│  └────────────┘  └──────────────┘  └────────────────────┘  │
│                                                             │
│  ┌──────────────────────────────────────────────────────┐   │
│  │             Modelos SQLAlchemy                        │   │
│  │   User (id, username, password)                      │   │
│  │   Customer (id, first_name, last_name, email,        │   │
│  │             ccn, username, password)                  │   │
│  └───────────────────────┬──────────────────────────────┘   │
└──────────────────────────┼──────────────────────────────────┘
                           │
                           ▼
                ┌────────────────────┐
                │   SQLite (test.db) │
                │   Tablas: user,    │
                │   customer         │
                └────────────────────┘

          ┌──────────────────────────┐
          │  Almacenamiento local    │
          │  /Files/ (uploads)       │
          └──────────────────────────┘
```

## 2. Inventario de endpoints y privilegios actuales

| Endpoint              | Método | Autenticación      | Descripción                          |
|-----------------------|--------|--------------------|--------------------------------------|
| `/`                   | GET    | Ninguna            | Sitemap con todas las rutas          |
| `/register/user`      | POST   | Ninguna            | Registrar un nuevo usuario           |
| `/register/customer`  | POST   | Ninguna            | Registrar un nuevo cliente           |
| `/login`              | POST   | Ninguna            | Login, devuelve JWT en header        |
| `/search`             | POST   | JWT (verify_jwt)   | Buscar clientes por username         |
| `/fetch/customer`     | POST   | JWT (verify_jwt)   | Obtener datos de cliente por ID      |
| `/get/<cust_id>`      | GET    | JWT (insecure_verify) | Obtener cliente — verificación insegura |
| `/xxe`                | GET    | Ninguna            | Página de subida de archivos DOCX    |
| `/xxe_uploader`       | POST   | Ninguna            | Procesamiento de archivos DOCX       |
| `/yaml`               | GET    | Ninguna            | Página de subida de archivos YAML    |
| `/yaml_hammer`        | POST   | Ninguna            | Procesamiento inseguro de YAML       |

**Observaciones sobre privilegios:**
- No hay roles diferenciados (admin, usuario, etc.): todos los usuarios autenticados tienen acceso a todo.
- El endpoint `/get/<id>` usa `insecure_verify` que no valida la firma del JWT.
- Los endpoints de registro y subida de archivos no requieren ninguna autenticación.
- El sitemap (`/`) expone todas las rutas de la aplicación a cualquier visitante.

## 3. Tres decisiones de diseño que violan Secure by Design

### Violación 1: SQL Injection en el endpoint `/search`

**Descripción del problema:**
En la línea 261 de `app.py`, la consulta SQL se construye concatenando directamente el input del usuario sin sanitización:
```python
str_query = "SELECT ... WHERE username = '%s';" % search_term
```

**Riesgo:**
Un atacante puede inyectar SQL arbitrario para extraer datos de cualquier tabla (usuarios, clientes, números de tarjeta de crédito), modificar registros o incluso eliminar tablas enteras.

**Vector de ataque:**
```
POST /search
{"search": "' UNION SELECT username, password, '' FROM user --"}
```
Esto devolvería las credenciales de todos los usuarios de la aplicación.

**Corrección propuesta:**
Usar el ORM de SQLAlchemy que ya está en el proyecto, o en su defecto consultas parametrizadas:
```python
mycust = Customer.query.filter_by(username=search_term).first()
```

---

### Violación 2: Verificación JWT insegura y secretos débiles hardcodeados

**Descripción del problema:**
- La función `insecure_verify()` (línea 96) decodifica el JWT con `verify=False`, lo que significa que acepta cualquier token sin validar la firma.
- Las claves secretas están hardcodeadas en el código fuente (líneas 27-28): `SECRET_KEY_HMAC = 'secret'` y `SECRET_KEY_HMAC_2 = 'am0r3C0mpl3xK3y'`.
- El usuario admin se crea con la contraseña `admin123` en texto plano (línea 63).

**Riesgo:**
- Cualquier persona puede fabricar un token JWT válido ya que la firma no se verifica en `/get/<id>`.
- Si el código fuente se filtra (o el atacante lo adivina), las claves secretas permiten forjar tokens para cualquier usuario.
- Las contraseñas en texto plano permiten acceso inmediato si se accede a la base de datos.

**Vector de ataque:**
Un atacante puede crear un JWT con cualquier payload y acceder a `/get/<id>` para extraer datos de clientes (incluyendo números de tarjeta de crédito).

**Corrección propuesta:**
- Eliminar `insecure_verify` y usar siempre `verify_jwt` con validación completa.
- Mover las claves secretas a variables de entorno.
- Usar hashing seguro (bcrypt) para las contraseñas.
- Rotar la clave `SECRET_KEY_HMAC` a un valor aleatorio largo.

---

### Violación 3: Deserialización insegura de YAML sin restricciones

**Descripción del problema:**
En la línea 329, se usa `yaml.load(y)` sin el parámetro `Loader=SafeLoader`. La función `yaml.load()` por defecto permite la ejecución de código Python arbitrario a través de constructores YAML especiales.

Además, los endpoints de subida de archivos (`/xxe_uploader`, `/yaml_hammer`) no requieren autenticación y no validan el tipo, tamaño ni contenido de los archivos subidos.

**Riesgo:**
Un atacante puede subir un archivo YAML malicioso que ejecute comandos del sistema operativo en el servidor, obteniendo ejecución remota de código (RCE).

**Vector de ataque:**
```yaml
!!python/object/apply:os.system ['whoami']
```
Al subir este archivo al endpoint `/yaml_hammer`, el servidor ejecutaría el comando `whoami`.

**Corrección propuesta:**
- Usar `yaml.safe_load()` en lugar de `yaml.load()`.
- Requerir autenticación para los endpoints de subida.
- Validar tipo MIME, extensión y tamaño de los archivos.
- Almacenar archivos fuera del directorio público.

---

## 4. Backlog técnico priorizado

| Prioridad | Cambio                                         | Coste estimado | Criterio de aceptación                                                       |
|-----------|-------------------------------------------------|----------------|-------------------------------------------------------------------------------|
| 1 (Crítica) | Corregir SQL injection en `/search`           | Bajo           | Todas las consultas usan ORM o parámetros; no se concatenan strings en SQL   |
| 2 (Crítica) | Eliminar `insecure_verify` y usar verificación JWT segura | Bajo  | Todos los endpoints protegidos validan firma, emisor y expiración del JWT    |
| 3 (Crítica) | Reemplazar `yaml.load()` por `yaml.safe_load()` | Bajo          | La deserialización YAML no permite ejecución de código arbitrario            |
| 4 (Alta)    | Mover secretos a variables de entorno          | Bajo           | No hay claves, contraseñas ni secretos hardcodeados en el código fuente      |
| 5 (Alta)    | Hashear contraseñas con bcrypt                 | Medio          | Las contraseñas se almacenan con hash + salt; login compara hashes           |
| 6 (Alta)    | Agregar autenticación a endpoints de subida    | Medio          | `/xxe_uploader` y `/yaml_hammer` requieren JWT válido                        |
| 7 (Alta)    | Corregir SSTI en handler 404 y en `/search`    | Bajo           | Se usa `render_template` con archivos, no `render_template_string` con datos del usuario |
| 8 (Media)   | Validar archivos subidos (tipo, tamaño, ruta)  | Medio          | Solo se aceptan extensiones permitidas; tamaño limitado; nombres sanitizados |
| 9 (Media)   | Hashear contraseñas con MD5 → bcrypt en registro | Bajo         | `/register/user` usa bcrypt en vez de MD5                                    |
| 10 (Baja)   | Ocultar el sitemap público                     | Bajo           | La ruta `/` no expone rutas internas a usuarios no autenticados              |
