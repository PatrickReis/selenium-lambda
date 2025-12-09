# Dockerfile para AWS Lambda com Selenium e Chrome
# Autor: Patrick Reis
# Data: 2025-12-09

# Usar imagem base oficial do Lambda para Python 3.14
FROM public.ecr.aws/lambda/python:3.14

# Instalar dependências do sistema necessárias para o Chrome
RUN dnf install -y \
    atk \
    cups-libs \
    gtk3 \
    libXcomposite \
    alsa-lib \
    libXcursor \
    libXdamage \
    libXext \
    libXi \
    libXrandr \
    libXScrnSaver \
    libXtst \
    pango \
    at-spi2-atk \
    libXt \
    xorg-x11-server-Xvfb \
    xorg-x11-xauth \
    dbus-glib \
    dbus-glib-devel \
    nss \
    mesa-libgbm \
    libdrm \
    libgbm \
    libxshmfence \
    unzip && \
    dnf clean all

# Baixar e instalar ChromeDriver
RUN curl -Lo "/tmp/chromedriver-linux64.zip" \
    "https://storage.googleapis.com/chrome-for-testing-public/131.0.6778.204/linux64/chromedriver-linux64.zip" && \
    unzip /tmp/chromedriver-linux64.zip -d /opt/ && \
    mv /opt/chromedriver-linux64/chromedriver /opt/chromedriver && \
    chmod +x /opt/chromedriver && \
    rm -rf /tmp/chromedriver-linux64.zip /opt/chromedriver-linux64

# Baixar e instalar Chrome Headless
RUN curl -Lo "/tmp/chrome-linux64.zip" \
    "https://storage.googleapis.com/chrome-for-testing-public/131.0.6778.204/linux64/chrome-linux64.zip" && \
    unzip /tmp/chrome-linux64.zip -d /opt/ && \
    mv /opt/chrome-linux64 /opt/chrome && \
    chmod +x /opt/chrome/chrome && \
    rm -rf /tmp/chrome-linux64.zip

# Criar symlink para headless-chromium
RUN ln -s /opt/chrome/chrome /opt/headless-chromium

# Configurar variáveis de ambiente
ENV HOME=/tmp
ENV TMPDIR=/tmp
ENV FONTCONFIG_PATH=/opt/fonts

# Instalar Selenium e dependências Python
RUN pip3 install --no-cache-dir \
    selenium \
    urllib3 \
    certifi

# Copiar código da função Lambda
COPY lambda_function.py ${LAMBDA_TASK_ROOT}/

# Garantir permissões corretas
RUN chmod 644 ${LAMBDA_TASK_ROOT}/lambda_function.py && \
    chmod -R 755 /opt/chrome

# Definir o handler
CMD [ "lambda_function.lambda_handler" ]
