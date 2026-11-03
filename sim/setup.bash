source /opt/ros/humble/setup.bash
source /usr/share/gazebo/setup.bash
source "${LUS_DIR:-/opt/lus}/laser_uav_system_ws/install/setup.bash"

# Stops Gazebo hanging at startup trying to download models. Must come after gazebo/setup.bash.
export GAZEBO_MODEL_DATABASE_URI=""

export RCUTILS_COLORIZED_OUTPUT=1
export RCUTILS_CONSOLE_OUTPUT_FORMAT='[{severity}] [{time}] [{name}]: {message}'
export PYTHONWARNINGS='ignore:::setuptools.command.install,ignore:::setuptools.command.easy_install,ignore:::pkg_resources'

if [ -f "${QADT_WORKSPACE:-$HOME/ws}/install/setup.bash" ]; then
    source "${QADT_WORKSPACE:-$HOME/ws}/install/setup.bash"
fi