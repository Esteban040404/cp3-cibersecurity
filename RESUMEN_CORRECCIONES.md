# Resumen de correcciones priorizadas y plan de seguimiento

## Corrección 1 — Inyección SQL en `/search` (Impacto: Crítico)

**Problema:** La consulta SQL se construía concatenando directamente la entrada del usuario (`%s` con format string), lo que permite a un atacante inyectar sentencias SQL arbitrarias y extraer datos sensibles como números de tarjeta de crédito y credenciales.

**Corrección aplicada:** Se reemplazó la concatenación por una consulta parametrizada usando placeholders (`?`), donde el motor de base de datos se encarga de escapar correctamente los valores. Esto elimina por completo el vector de inyección SQL.

**Viabilidad:** Alta — el cambio fue de una sola línea y no afecta la funcionalidad existente.

---

## Corrección 2 — Secretos hardcodeados y verificación JWT insegura (Impacto: Crítico)

**Problema:** Las claves secretas para JWT y Flask estaban escritas directamente en el código fuente (`'secret'`, `'am0r3C0mpl3xK3y'`). La contraseña del administrador era `admin123` en texto plano. Además, el endpoint `/get/<id>` usaba una función que decodificaba tokens JWT sin validar la firma (`verify=False`), permitiendo a cualquiera fabricar tokens falsos.

**Corrección aplicada:** Se movieron los secretos a variables de entorno con `os.environ.get()`. La contraseña del admin se almacena con hash SHA-256. La función `insecure_verify` ahora delega a `verify_jwt`, que valida firma, emisor y expiración.

**Viabilidad:** Alta — no requiere cambios en la lógica de negocio; solo configurar las variables de entorno al desplegar.

---

## Corrección 3 — Deserialización YAML insegura y SSTI (Impacto: Alto)

**Problema:** El endpoint `/yaml_hammer` usaba `yaml.load()` sin `SafeLoader`, lo que permite ejecución remota de código mediante archivos YAML maliciosos. Además, el handler de error 404 y el bloque de error en `/search` concatenaban datos del usuario directamente en templates con `render_template_string`, habilitando Server-Side Template Injection.

**Corrección aplicada:** Se reemplazó `yaml.load()` por `yaml.safe_load()`. En los templates, los datos del usuario ahora se pasan como variables de contexto (`{{ url }}`, `{{ error_msg }}`) en lugar de concatenarse, aprovechando el auto-escape de Jinja2.

**Viabilidad:** Alta — cambios mínimos que no alteran el comportamiento funcional.

---

## Plan de seguimiento

| Acción | Plazo | Responsable |
|--------|-------|-------------|
| Actualizar todas las dependencias a versiones sin CVEs críticos (especialmente PyYAML, Werkzeug, PyJWT) | 1 semana | Equipo de desarrollo |
| Migrar de Python 2.7 a Python 3.x (el Dockerfile usa `python:2.7.14-jessie` que ya no recibe soporte) | 2 semanas | Equipo de desarrollo |
| Implementar hashing con bcrypt en lugar de SHA-256 para passwords | 1 semana | Equipo de desarrollo |
| Agregar validación de archivos subidos (tipo MIME, extensión, tamaño) en `/xxe_uploader` y `/yaml_hammer` | 1 semana | Equipo de desarrollo |
| Integrar bandit y pylint en pipeline CI para detección temprana | Inmediato | DevOps |
| Establecer política de actualización de dependencias: revisión semanal de CVEs críticos, actualización mensual general | Continuo | Equipo de desarrollo |
