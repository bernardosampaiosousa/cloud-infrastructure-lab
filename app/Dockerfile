FROM python:3.12-slim
WORKDIR /app
COPY server.py .
RUN useradd --system --uid 10001 app
USER app
EXPOSE 8080
CMD ["python", "server.py"]
