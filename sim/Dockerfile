# syntax=docker/dockerfile:1
# ICUAS 2027 simulation image: LASER UAV System + Crazyflie overlay

FROM ros:humble-ros-base

ENV ROS_DISTRO=humble \
    DEBIAN_FRONTEND=noninteractive \
    USERNAME=qadt \
    LUS_DIR=/opt/lus

SHELL ["/bin/bash", "-c"]

ARG BUILD_JOBS=4

RUN apt-get update && apt-get install -y \
    build-essential \
    cmake \
    ninja-build \
    ccache \
    gdb \
    git \
    clang-format \
    python3-dev \
    python3-pip \
    python3-setuptools \
    python3-wheel \
    python3-vcstool \
    curl \
    wget \
    file \
    rsync \
    vim \
    neovim \
    nano \
    tmux \
    tmuxinator \
    sudo \
    gosu \
    gazebo \
    libgazebo-dev \
    ros-humble-desktop \
    ros-humble-gazebo-ros-pkgs \
    protobuf-compiler \
    libprotobuf-dev \
    libprotoc-dev \
    libopencv-dev \
    libxml2-utils \
    libeigen3-dev \
    libboost-all-dev \
    libceres-dev \
    libunwind-dev \
    libgstreamer1.0-dev \
    libgstreamer-plugins-base1.0-dev \
    gstreamer1.0-plugins-base \
    gstreamer1.0-plugins-good \
    ros-humble-mavlink \
    ros-humble-pcl-ros \
    ros-humble-pcl-conversions \
    ros-humble-micro-ros-msgs \
    ros-humble-rosbag2 \
    ros-humble-plotjuggler-ros \
    mesa-utils \
    libgl1 \
    libglx-mesa0 \
    && rm -rf /var/lib/apt/lists/*

ARG USER_UID=1000
ARG USER_GID=1000
RUN groupadd --gid ${USER_GID} ${USERNAME} \
    && useradd --uid ${USER_UID} --gid ${USER_GID} --create-home --shell /bin/bash ${USERNAME} \
    && usermod -aG sudo,video,dialout ${USERNAME} \
    && echo "${USERNAME} ALL=(ALL) NOPASSWD:ALL" > /etc/sudoers.d/${USERNAME} \
    && chmod 0440 /etc/sudoers.d/${USERNAME}

# PX4 is in its own layer so bumping a LASER version doesn't recompile it.
COPY repos/px4.repos /tmp/px4.repos
RUN mkdir -p ${LUS_DIR}/laser_uav_system/ros_packages \
    && vcs import --recursive --input /tmp/px4.repos ${LUS_DIR}/laser_uav_system/ros_packages

# numpy<2: ROS Humble's Python packages are compiled against numpy 1.x.
RUN pip3 install --no-cache-dir \
    "numpy<2" \
    packaging==24.2 \
    -r ${LUS_DIR}/laser_uav_system/ros_packages/px4_firmware/Tools/setup/requirements.txt

# Same steps as laser_uav_simulation/scripts/build_px4_firmware.sh
RUN cd ${LUS_DIR}/laser_uav_system/ros_packages/px4_firmware \
    && make px4_sitl_default \
    && mkdir -p build/px4_sitl_default/build_gazebo-classic \
    && cd build/px4_sitl_default/build_gazebo-classic \
    && cmake -DCMAKE_BUILD_TYPE=Release ../../../Tools/simulation/gazebo-classic/sitl_gazebo-classic \
    && make -j${BUILD_JOBS}

RUN cd ${LUS_DIR}/laser_uav_system/ros_packages/micro_xrce_dds_agent \
    && cmake -S . -B build \
    && cmake --build build -j${BUILD_JOBS} \
    && cmake --install build \
    && ldconfig

COPY repos/lus.repos /tmp/lus.repos
RUN vcs import --recursive --input /tmp/lus.repos ${LUS_DIR}

# BLASFEO is pinned to a baseline CPU on x86: the default tunes for the build
# machine's CPU, so an image built on GitHub could crash on older laptops.
ENV ACADOS_SOURCE_DIR=${LUS_DIR}/laser_uav_system/ros_packages/laser_uav_controllers/acados
RUN if [ "$(uname -m)" = "x86_64" ]; then BLASFEO_TARGET=X64_INTEL_HASWELL; \
    else BLASFEO_TARGET=ARMV8A_ARM_CORTEX_A57; fi \
    && mkdir -p ${ACADOS_SOURCE_DIR}/build \
    && cd ${ACADOS_SOURCE_DIR}/build \
    && cmake -DACADOS_WITH_QPOASES=ON -DBLASFEO_TARGET=${BLASFEO_TARGET} .. \
    && make install -j${BUILD_JOBS}

# LASER commits a pre-compiled x86 NMPC solver; rebuild it from source on arm64.
RUN if [ "$(uname -m)" != "x86_64" ]; then \
        cd ${LUS_DIR}/laser_uav_system/ros_packages/laser_uav_controllers/scripts/multirotor_ode \
        && find . -name '*.o' -delete \
        && rm -f libacados_ocp_solver_multirotor_ode.so \
        && make ocp_shared_lib \
            INCLUDE_PATH=${ACADOS_SOURCE_DIR}/include \
            LIB_PATH=${ACADOS_SOURCE_DIR}/lib; \
    fi

# PX4 writes parameter/log files into ROMFS at runtime, so it must stay
# writable for whatever UID the container runs as.
RUN LASER_UAV_SYSTEM=${LUS_DIR}/laser_uav_system ${LUS_DIR}/laser_crazyflie/install_crazyflie.sh \
    && chmod -R a+rwX ${LUS_DIR}/laser_uav_system/ros_packages/laser_uav_simulation/ROMFS \
    && mkdir -p ${LUS_DIR}/laser_uav_system_ws/src \
    && cd ${LUS_DIR}/laser_uav_system_ws/src \
    && for pkg in ${LUS_DIR}/laser_uav_system/ros_packages/*; do \
        case "$(basename "${pkg}")" in \
            px4_firmware|micro_xrce_dds_agent) ;; \
            *) ln -s "${pkg}" . ;; \
        esac; \
    done

# ardupilot_msgs is optional in laser_uav_hw_api and only needed for ArduPilot.
RUN apt-get update \
    && rosdep update --rosdistro ${ROS_DISTRO} \
    && rosdep install --from-paths ${LUS_DIR}/laser_uav_system_ws/src \
        --ignore-src -y -r --rosdistro ${ROS_DISTRO} --skip-keys "ardupilot_msgs" \
    && rm -rf /var/lib/apt/lists/*

RUN source /opt/ros/${ROS_DISTRO}/setup.bash \
    && cd ${LUS_DIR}/laser_uav_system_ws \
    && MAKEFLAGS="-j2" colcon build --symlink-install --parallel-workers ${BUILD_JOBS} \
        --cmake-args -DCMAKE_BUILD_TYPE=Release \
        -DCMAKE_C_FLAGS="-Wno-error" -DCMAKE_CXX_FLAGS="-Wno-error" -Wno-dev

#false for sim, true for real comp.
ENV REAL_UAV=false

# The variables LASER's install.sh normally appends to ~/.bashrc
ENV PX4_GAZEBO_BUILD=${LUS_DIR}/laser_uav_system/ros_packages/px4_firmware/build/px4_sitl_default/build_gazebo-classic
ENV LD_LIBRARY_PATH=${ACADOS_SOURCE_DIR}/lib:${PX4_GAZEBO_BUILD} \
    GAZEBO_PLUGIN_PATH=${PX4_GAZEBO_BUILD} \
    GAZEBO_MODEL_PATH=${LUS_DIR}/laser_uav_system/ros_packages/px4_firmware/Tools/simulation/gazebo-classic/sitl_gazebo-classic/models:${LUS_DIR}/laser_uav_system/ros_packages/laser_uav_simulation/models:${LUS_DIR}/laser_uav_system/ros_packages/laser_uav_simulation/core/models

ENV NVIDIA_VISIBLE_DEVICES=all \
    NVIDIA_DRIVER_CAPABILITIES=all \
    QT_X11_NO_MITSHM=1

COPY setup.bash ${LUS_DIR}/setup.bash
RUN echo "source ${LUS_DIR}/setup.bash" >> /etc/bash.bashrc

# LASER's scripts hardcode ~/git/laser_uav_system and ~/laser_uav_system_ws.
# Symlinks keep the real files in /opt/lus so the home folder stays tiny and
# the UID remap in entrypoint.sh is instant. ~/ws is where the team repo mounts.
RUN mkdir -p /home/${USERNAME}/git /home/${USERNAME}/ws \
    && ln -s ${LUS_DIR}/laser_uav_system /home/${USERNAME}/git/laser_uav_system \
    && ln -s ${LUS_DIR}/laser_uav_system_ws /home/${USERNAME}/laser_uav_system_ws \
    && chown -R ${USERNAME}:${USERNAME} /home/${USERNAME}

COPY entrypoint.sh /usr/local/bin/entrypoint.sh
RUN chmod +x /usr/local/bin/entrypoint.sh

LABEL org.opencontainers.image.source="https://github.com/Queen-s-Aerospace-Design-Team/icuas27_docker"

WORKDIR /home/${USERNAME}/ws
ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
CMD ["bash"]