FROM python:2.7.14-jessie

WORKDIR /apps/

COPY app/ /apps/

WORKDIR /apps/

RUN pip install -U pip setuptools && pip install -r /apps/requirements.txt

# Crear usuario no-root para ejecutar la aplicacion (principio de menor privilegio)
RUN useradd -m appuser && chown -R appuser:appuser /apps
USER appuser

EXPOSE 5050

ENTRYPOINT ["python"]

CMD ["app.py"]