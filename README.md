# Práctica CP3 — Seguridad en Desarrollo de Software

## Descripción

Auditoría de seguridad y corrección de vulnerabilidades sobre el repositorio **Vulnerable-Flask-App** (we45), una aplicación Flask intencionalmente vulnerable que incluye: inyección SQL, SSTI, deserialización YAML insegura, JWT con verificación débil, credenciales hardcodeadas, hash MD5 y más.

## Pasos para levantar el entorno

### 1. Clonar el repositorio
```bash
git clone https://github.com/we45/Vulnerable-Flask-App.git repo-practica
cd repo-practica
```

### 2. Crear entorno virtual e instalar dependencias de análisis
```bash
python3 -m venv venv
source venv/bin/activate        # Linux/Mac
# venv\Scripts\activate          # Windows
pip install pylint bandit pip-audit
```

> **Nota:** Las dependencias de la aplicación (`app/requirements.txt`) son para Python 2.7 y no se instalan en el entorno de análisis. La app se ejecuta dentro de Docker.

### 3. Ejecutar la aplicación (Docker)
```bash
docker build -t vulnerable-flask .
docker run -p 5050:5050 vulnerable-flask
```

## Ejecución de herramientas de análisis

### Bandit (SAST)
```bash
bandit -r app/ -f json -o bandit_report.json
```

### Pylint
```bash
pylint app/app.py --disable=C,R > pylint_report.txt
```

### Auditoría de dependencias
```bash
pip-audit -r app/requirements.txt -f json -o pip_audit_report.json
```
> Si pip-audit falla por incompatibilidad con Python 2.7, se puede revisar manualmente cada paquete contra la base de datos de PyPI Advisory o NIST NVD. El reporte `pip_audit_report.json` incluido fue generado con este método.

## Estructura de branches

| Branch | Contenido |
|--------|-----------|
| `master` | Código original vulnerable (sin modificaciones) |
| `ejercicio2-menor-privilegio` | Correcciones de privilegios: secretos a env vars, hash de passwords, usuario no-root en Docker, JWT seguro |
| `ejercicio3-validacion-entradas` | + Correcciones de validación: SQL parametrizado, SSTI corregido, yaml.safe_load, SHA-256 en registro |

## Entregables

| Archivo | Descripción |
|---------|-------------|
| `ANALISIS_DISENO.md` | Ejercicio 1: diagrama de componentes, inventario de endpoints, violaciones Secure by Design, backlog |
| `bandit_report_ANTES.json` | Reporte Bandit sobre código original (9 hallazgos) |
| `bandit_report.json` | Reporte Bandit después de correcciones (2 hallazgos) |
| `pylint_report.txt` | Reporte Pylint sobre el código |
| `pip_audit_report.json` | Auditoría de dependencias con CVEs identificados |
| `RESUMEN_CORRECCIONES.md` | Documento resumen con las 3 correcciones priorizadas y plan de seguimiento |

## Commits realizados

Los commits se encuentran en las branches `ejercicio2-menor-privilegio` y `ejercicio3-validacion-entradas`. Se pueden revisar con:

```bash
git log --oneline --all
```
