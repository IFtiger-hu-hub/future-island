import QtQuick

Item {
    id: root
    visible: false

    property real target: 0.0
    property real value: 0.0
    property real velocity: 0.0

    property real stiffness: 360.0
    property real damping: 27.0
    property real mass: 1.0
    property real epsilon: 0.0008
    property real velocityEpsilon: 0.004

    readonly property bool animating: frameAnim.running

    function snap() {
        value = target
        velocity = 0.0
        frameAnim.running = false
    }

    function snapTo(val) {
        target = val
        value = val
        velocity = 0.0
        frameAnim.running = false
    }

    onTargetChanged: {
        if (Math.abs(target - value) > epsilon || Math.abs(velocity) > velocityEpsilon) {
            if (!frameAnim.running) {
                frameAnim.running = true
            }
        }
    }

    FrameAnimation {
        id: frameAnim
        running: false

        onTriggered: {
            const totalDt = Math.min(frameTime, 0.033)
            if (totalDt <= 0) {
                return
            }
            const steps = totalDt > 0.01 ? 2 : 1
            const dt = totalDt / steps
            const invMass = 1.0 / Math.max(0.1, root.mass)

            for (let i = 0; i < steps; ++i) {
                const disp = root.value - root.target
                const force = -root.stiffness * disp - root.damping * root.velocity
                root.velocity += force * invMass * dt
                root.value += root.velocity * dt
            }

            if (Math.abs(root.target - root.value) < root.epsilon &&
                Math.abs(root.velocity) < root.velocityEpsilon) {
                root.value = root.target
                root.velocity = 0.0
                frameAnim.running = false
            }
        }
    }
}
