# Base image for the StormSha blog (Django 1.11).
#
# Django 1.11 only supports Python 3.4 - 3.7, so we install Python 3.7 from the
# deadsnakes PPA on top of Ubuntu 24.04. All slow, stable system dependencies
# (Python, build tools, MySQL client/dev libraries and the MariaDB server used
# as the local database) live here. Repository-specific setup (virtualenv, pip
# install, database seeding) happens later in the install step, where the
# checked-out source is available.
FROM ubuntu:24.04

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        software-properties-common ca-certificates curl git gnupg locales sudo \
    && add-apt-repository -y ppa:deadsnakes/ppa \
    && apt-get update \
    && apt-get install -y --no-install-recommends \
        python3.7 python3.7-venv python3.7-dev python3.7-distutils \
        build-essential pkg-config \
        default-libmysqlclient-dev \
        mariadb-server mariadb-client \
        libjpeg-dev zlib1g-dev libfreetype6-dev \
    && rm -rf /var/lib/apt/lists/*

# The project uses Chinese content and the zh-hans locale; generate a UTF-8
# locale so the console and MariaDB handle multibyte text cleanly.
RUN locale-gen en_US.UTF-8
ENV LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8

# The "ubuntu" user (uid 1000) ships with the ubuntu:24.04 image. Give it
# passwordless sudo so setup and start scripts can run without prompts.
RUN usermod -aG sudo ubuntu \
    && echo 'ubuntu ALL=(ALL) NOPASSWD:ALL' > /etc/sudoers.d/90-ubuntu \
    && chmod 0440 /etc/sudoers.d/90-ubuntu

USER ubuntu
WORKDIR /home/ubuntu
