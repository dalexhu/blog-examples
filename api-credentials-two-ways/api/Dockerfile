FROM python:3.12-slim
RUN pip install --no-cache-dir --disable-pip-version-check "PyJWT[crypto]==2.10.1"
WORKDIR /app
COPY *.py ./
CMD ["python", "-u", "api.py"]
