# CleanVoice Studio — ZIP থেকে সরাসরি বিল্ড!
# রিপোতে শুধু এই Dockerfile + cleanvoice-studio.zip রাখলেই হবে।
#
# Stage 1: AI মডেল ONNX-এ এক্সপোর্ট (torch শুধু এখানে, ফাইনাল ইমেজে যায় না)
FROM python:3.11-slim AS onnx-export
ENV PIP_NO_CACHE_DIR=1
RUN pip install torch --index-url https://download.pytorch.org/whl/cpu \
 && pip install denoiser onnx onnxscript
COPY cleanvoice-studio.zip /tmp/app.zip
RUN python -c "import zipfile; zipfile.ZipFile('/tmp/app.zip').extractall('/src')" \
 && mkdir -p /out && python /src/export_onnx.py

# Stage 2: হালকা রানটাইম (~400MB RAM) — ZIP খুলে অ্যাপ বসানো
FROM python:3.11-slim
ENV PYTHONUNBUFFERED=1 PIP_NO_CACHE_DIR=1
WORKDIR /app

COPY cleanvoice-studio.zip /tmp/app.zip
RUN python -c "import zipfile; zipfile.ZipFile('/tmp/app.zip').extractall('/app')" \
 && pip install -r requirements-slim.txt \
 && mkdir -p uploads outputs static models \
 && { [ -f models/bd.rnnn ] || python -c "import urllib.request; urllib.request.urlretrieve('https://raw.githubusercontent.com/GregorR/rnnoise-models/master/beguiling-drafter-2018-08-30/bd.rnnn','models/bd.rnnn')"; }

COPY --from=onnx-export /out/dns48_5s.onnx models/dns48_5s.onnx

EXPOSE 10000
ENV ENGINE=auto
CMD gunicorn app:app --bind 0.0.0.0:${PORT:-10000} --workers 1 --threads 4 --timeout 900
