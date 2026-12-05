# Multi-stage build keeps the final image small - the builder stage has pip's
# cache and build tools, none of which need to ship to production.
FROM python:3.12-slim AS builder
WORKDIR /build
COPY app/requirements.txt .
RUN pip install --no-cache-dir --user -r requirements.txt

FROM python:3.12-slim
WORKDIR /app

# Run as a non-root user - a container escape or RCE in the app shouldn't also
# hand the attacker root inside the container.
RUN useradd --create-home --shell /bin/false appuser
COPY --from=builder /root/.local /home/appuser/.local
COPY app/ .
RUN chown -R appuser:appuser /app
USER appuser

ENV PATH=/home/appuser/.local/bin:$PATH
ENV PYTHONUNBUFFERED=1

EXPOSE 8080

# Docker's own health check, independent of Kubernetes' probes - useful when
# running via plain `docker run` or docker-compose without an orchestrator.
HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
    CMD python -c "import urllib.request; urllib.request.urlopen('http://localhost:8080/health')" || exit 1

CMD ["gunicorn", "--bind", "0.0.0.0:8080", "--workers", "2", "--access-logfile", "-", "main:app"]
