import CoreMotion
import SceneKit
import UIKit

final class DioramaSceneController: NSObject, SCNSceneRendererDelegate {
    let scene = SCNScene()

    private let dioramaPivot = SCNNode()
    private let sunLightNode = SCNNode()
    private let ambientLightNode = SCNNode()
    private let rimLightNode = SCNNode()
    private let cloudRoot = SCNNode()
    private let cloudMat = SCNMaterial()
    private var clouds: [(node: SCNNode, baseY: Double, scale: Double, speed: Double)] = []

    private let rainEmitterNode = SCNNode()
    private let rainSystem = SCNParticleSystem()
    private let snowEmitterNode = SCNNode()
    private let snowSystem = SCNParticleSystem()
    private let starsRoot = SCNNode()

    private var worlds: [DioramaWorldID: DioramaWorld] = [:]
    private var activeWorldID: DioramaWorldID = .tokyo
    private var atmosphere: AtmosphereState = AtmosphereState.compute(hour: 2.5, weather: .rain)

    private var targetRotY: Float = 0
    private var targetRotX: Float = 0
    private var currentRotY: Float = 0
    private var currentRotX: Float = 0
    private var gyroOffsetY: Float = 0
    private var gyroOffsetX: Float = 0
    private var switchPop: Float = 1.0

    private var lastFrameTime: TimeInterval?
    private var elapsed: Double = 0
    private let motionManager = CMMotionManager()

    weak var attachedView: SCNView?

    override init() {
        super.init()
        setupCameraAndLights()
        setupWorlds()
        setupCloudsAndParticles()
        startSubtleGyroParallax()
    }

    deinit {
        motionManager.stopDeviceMotionUpdates()
    }

    private func setupCameraAndLights() {
        let camera = SCNCamera()
        camera.fieldOfView = 26.5
        camera.zNear = 0.5
        camera.zFar = 70.0
        camera.wantsHDR = true
        camera.wantsExposureAdaptation = false
        camera.exposureOffset = -0.18
        camera.bloomIntensity = 0.18
        camera.bloomThreshold = 1.18
        camera.bloomBlurRadius = 4.0

        let cameraNode = SCNNode()
        cameraNode.camera = camera
        cameraNode.position = v3(12.2, 10.6, 12.4)
        cameraNode.look(at: v3(0, 0.55, 0))
        scene.rootNode.addChildNode(cameraNode)

        let ambient = SCNLight()
        ambient.type = .ambient
        ambient.color = UIColor(red: 0.45, green: 0.52, blue: 0.78, alpha: 1.0)
        ambient.intensity = 420
        ambientLightNode.light = ambient
        scene.rootNode.addChildNode(ambientLightNode)

        let sun = SCNLight()
        sun.type = .directional
        sun.color = UIColor(red: 1.0, green: 0.96, blue: 0.87, alpha: 1.0)
        sun.intensity = 1050
        sun.castsShadow = true
        sun.shadowRadius = 4.0
        sun.shadowColor = UIColor(white: 0.0, alpha: 0.45)
        sun.shadowSampleCount = 8
        sun.orthographicScale = 5.0
        sunLightNode.light = sun
        sunLightNode.position = v3(6, 10, 5)
        sunLightNode.look(at: v3(0, 0, 0))
        scene.rootNode.addChildNode(sunLightNode)

        let rim = SCNLight()
        rim.type = .directional
        rim.color = UIColor(red: 0.49, green: 0.64, blue: 1.0, alpha: 1.0)
        rim.intensity = 320
        rimLightNode.light = rim
        rimLightNode.position = v3(-7, 5, -6)
        rimLightNode.look(at: v3(0, 0, 0))
        scene.rootNode.addChildNode(rimLightNode)

        dioramaPivot.position = v3(0, 0.25, 0)
        scene.rootNode.addChildNode(dioramaPivot)
    }

    private func setupWorlds() {
        let all: [DioramaWorld] = [
            TokyoDioramaWorld(),
            LondonDioramaWorld(),
            ArabiaDioramaWorld(),
            NewYorkDioramaWorld(),
            ZermattDioramaWorld(),
            PeggysCoveDioramaWorld(),
            KyotoDioramaWorld()
        ]
        for w in all {
            w.root.isHidden = (w.worldID != activeWorldID)
            dioramaPivot.addChildNode(w.root)
            worlds[w.worldID] = w
        }
    }

    private func setupCloudsAndParticles() {
        // Stylized floating 3D low-poly clouds
        cloudMat.lightingModel = .physicallyBased
        cloudMat.diffuse.contents = UIColor(red: 0.54, green: 0.59, blue: 0.80, alpha: 1.0)
        cloudMat.emission.contents = UIColor(red: 0.36, green: 0.42, blue: 0.64, alpha: 1.0)
        cloudMat.emission.intensity = 0.32
        cloudMat.roughness.contents = CGFloat(0.95)
        cloudMat.metalness.contents = CGFloat(0.0)

        let seeds: [(Double, Double, Double, Double, Double)] = [
            (-2.05, 3.55, -1.65, 0.90, 0.16),
            (1.75, 3.70, -1.35, 0.98, 0.12),
            (0.25, 3.90, -2.35, 0.78, 0.19),
            (-1.85, 3.50, 1.45, 0.68, 0.14),
            (1.95, 3.35, 1.05, 0.72, 0.15)
        ]
        for (x, y, z, s, sp) in seeds {
            let cg = SCNNode()
            let puffs: [(Double, Double, Double, CGFloat)] = [
                (0, 0, 0, 0.34), (0.28, -0.04, 0.05, 0.25),
                (-0.27, -0.05, -0.04, 0.24), (0.10, 0.14, -0.06, 0.22)
            ]
            for (px, py, pz, r) in puffs {
                let geo = SCNSphere(radius: r)
                geo.segmentCount = 10
                geo.materials = [cloudMat]
                let m = SCNNode(geometry: geo)
                m.position = v3(px, py, pz)
                m.scale = v3(1.15, 0.82, 1.0)
                cg.addChildNode(m)
            }
            cg.position = v3(x, y, z)
            cloudRoot.addChildNode(cg)
            clouds.append((cg, y, s, sp))
        }
        scene.rootNode.addChildNode(cloudRoot)

        // Delicate crisp Rain Particle System
        rainSystem.birthRate = 110
        rainSystem.particleLifeSpan = 0.95
        rainSystem.particleLifeSpanVariation = 0.2
        rainSystem.emitterShape = SCNBox(width: 6.2, height: 0.1, length: 6.2, chamferRadius: 0)
        rainSystem.particleImage = ProceduralTextures.rainStreakTexture()
        rainSystem.particleSize = 0.042
        rainSystem.particleColor = UIColor(red: 0.78, green: 0.90, blue: 1.0, alpha: 0.52)
        rainSystem.particleVelocity = 5.4
        rainSystem.emittingDirection = v3(0.22, -1.0, 0.0)
        rainSystem.stretchFactor = 0.045
        rainSystem.blendMode = .additive
        rainEmitterNode.position = v3(-0.3, 4.3, 0)
        rainEmitterNode.addParticleSystem(rainSystem)
        scene.rootNode.addChildNode(rainEmitterNode)

        // Crisp sparkling Snow Particle System
        snowSystem.birthRate = 0
        snowSystem.particleLifeSpan = 4.6
        snowSystem.particleLifeSpanVariation = 1.2
        snowSystem.emitterShape = SCNBox(width: 6.2, height: 0.1, length: 6.2, chamferRadius: 0)
        snowSystem.particleImage = ProceduralTextures.softParticleDot(color: UIColor(red: 0.96, green: 0.98, blue: 1.0, alpha: 1.0))
        snowSystem.particleSize = 0.032
        snowSystem.particleSizeVariation = 0.015
        snowSystem.particleColor = UIColor(white: 1.0, alpha: 0.85)
        snowSystem.particleVelocity = 0.82
        snowSystem.emittingDirection = v3(0.12, -1.0, 0.06)
        snowSystem.spreadingAngle = 22
        snowSystem.blendMode = .additive
        snowEmitterNode.position = v3(0, 4.3, 0)
        snowEmitterNode.addParticleSystem(snowSystem)
        scene.rootNode.addChildNode(snowEmitterNode)

        // Subtle background night stars
        let starImg = ProceduralTextures.softParticleDot(color: .white)
        for i in 0..<36 {
            let p = SCNPlane(width: 0.09, height: 0.09)
            let m = SCNMaterial()
            m.lightingModel = .constant
            m.diffuse.contents = starImg
            m.blendMode = .add
            m.writesToDepthBuffer = false
            p.materials = [m]
            let n = SCNNode(geometry: p)
            let sx = Double((i * 31) % 100) / 100.0 * 11.0 - 5.5
            let sy = 3.0 + Double((i * 47) % 100) / 100.0 * 3.8
            let sz = -4.2 - Double((i * 19) % 100) / 100.0 * 3.8
            n.position = v3(sx, sy, sz)
            let bb = SCNBillboardConstraint()
            bb.freeAxes = .all
            n.constraints = [bb]
            starsRoot.addChildNode(n)
        }
        scene.rootNode.addChildNode(starsRoot)
    }

    private func startSubtleGyroParallax() {
        guard motionManager.isDeviceMotionAvailable else { return }
        motionManager.deviceMotionUpdateInterval = 1.0 / 30.0
        motionManager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
            guard let self, let attitude = motion?.attitude else { return }
            self.gyroOffsetY = Float(max(-0.18, min(0.18, attitude.roll * 0.25)))
            self.gyroOffsetX = Float(max(-0.10, min(0.10, (attitude.pitch - 0.65) * 0.16)))
        }
    }

    // MARK: - Public Controls

    func setWorld(_ id: DioramaWorldID, atmosphere: AtmosphereState) {
        if id != activeWorldID {
            worlds[activeWorldID]?.root.isHidden = true
            activeWorldID = id
            worlds[activeWorldID]?.root.isHidden = false
            switchPop = 0.86
        }
        updateAtmosphere(atmosphere)
    }

    func updateAtmosphere(_ env: AtmosphereState) {
        self.atmosphere = env
        let isRain = env.weather == .rain
        let isGale = env.weather == .gale
        let isSnow = env.weather == .snow

        rainSystem.birthRate = isGale ? 220 : (isRain ? 115 : 0)
        rainSystem.emittingDirection = isGale ? v3(0.65, -1.0, 0.1) : v3(0.18, -1.0, 0.0)
        rainSystem.particleVelocity = isGale ? 6.8 : 5.2

        snowSystem.birthRate = isSnow ? 95 : 0
        let softCloudCol = env.cloudRGB.mixed(with: RGBColor(hex: 0x6A76A8), t: env.nightFactor * 0.45).uiColor
        cloudMat.diffuse.contents = softCloudCol
        cloudMat.emission.contents = softCloudCol
        cloudMat.emission.intensity = CGFloat(0.22 + env.nightFactor * 0.25)
        cloudRoot.opacity = env.weather == .clear ? 0.55 : 0.92

        let starAlpha: CGFloat = env.weather == .clear ? CGFloat(env.nightFactor * 0.85) : (env.weather == .snow ? CGFloat(env.nightFactor * 0.3) : 0.0)
        starsRoot.opacity = starAlpha
    }

    func setDragTilt(dx: CGFloat, dy: CGFloat) {
        targetRotY = Float(max(-0.85, min(0.85, dx * 0.008)))
        targetRotX = Float(max(-0.22, min(0.26, dy * 0.004)))
    }

    func releaseDragTilt() {
        targetRotY = 0
        targetRotX = 0
    }

    func triggerEasterEgg() -> String {
        switchPop = 0.94
        return worlds[activeWorldID]?.triggerEasterEgg() ?? L10n.string("Magic sparked!")
    }

    /// Captures a square 360x360 PNG composited over the sky gradient for WidgetKit Home Screen widgets.
    func captureWidgetSnapshot(for worldID: DioramaWorldID, atmosphere: AtmosphereState) -> UIImage? {
        guard let view = attachedView else { return nil }
        let rawSnap = view.snapshot()
        guard rawSnap.size.width > 10, rawSnap.size.height > 10 else { return nil }

        let targetSize = CGSize(width: 360, height: 360)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: targetSize, format: format)
        return renderer.image { ctx in
            let cg = ctx.cgContext
            let colors = [atmosphere.topRGB.uiColor.cgColor, atmosphere.bottomRGB.uiColor.cgColor] as CFArray
            if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0.0, 1.0]) {
                cg.drawLinearGradient(grad, start: .zero, end: CGPoint(x: 0, y: targetSize.height), options: [])
            }

            // Center-crop the hero 3D diorama area from the portrait SCNView snapshot
            let srcW = rawSnap.size.width
            let srcH = rawSnap.size.height
            let cropSide = min(srcW, srcH * 0.58)
            let cropRect = CGRect(
                x: (srcW - cropSide) * 0.5,
                y: srcH * 0.18,
                width: cropSide,
                height: cropSide
            )
            let scale = rawSnap.scale
            let pixelCrop = CGRect(
                x: cropRect.origin.x * scale,
                y: cropRect.origin.y * scale,
                width: cropRect.size.width * scale,
                height: cropRect.size.height * scale
            )
            if let croppedCG = rawSnap.cgImage?.cropping(to: pixelCrop) {
                UIImage(cgImage: croppedCG).draw(in: CGRect(origin: .zero, size: targetSize))
            } else {
                rawSnap.draw(in: CGRect(origin: .zero, size: targetSize))
            }
        }
    }

    // MARK: - SCNSceneRendererDelegate (60fps frame loop)

    func renderer(_ renderer: SCNSceneRenderer, updateAtTime time: TimeInterval) {
        let dt: Double
        if let last = lastFrameTime {
            dt = min(0.05, max(0.001, time - last))
        } else {
            dt = 1.0 / 60.0
        }
        lastFrameTime = time
        elapsed += dt

        let env = atmosphere

        // Celestial sun / moon lighting
        let sunAngle = ((env.hour - 6.0) / 24.0) * Double.pi * 2.0
        sunLightNode.position = v3(
            cos(sunAngle) * 8.5,
            max(2.4, sin(sunAngle) * 9.5 + 3.5),
            5.5
        )
        sunLightNode.look(at: v3(0, 0, 0))
        sunLightNode.light?.color = env.sunRGB.uiColor
        let clearBoost = env.weather == .clear ? 1.15 : 0.72
        sunLightNode.light?.intensity = CGFloat((1320.0 * (1.0 - env.nightFactor) + 320.0 * env.nightFactor) * clearBoost)

        ambientLightNode.light?.color = env.ambientRGB.uiColor
        ambientLightNode.light?.intensity = CGFloat(620.0 * (1.0 - env.nightFactor) + 330.0 * env.nightFactor)

        // Elastic tilt + subtle floating bob + gyro parallax
        let damp = Float(min(1.0, dt * 7.0))
        currentRotY += ((targetRotY + gyroOffsetY) - currentRotY) * damp
        currentRotX += ((targetRotX + gyroOffsetX) - currentRotX) * damp
        switchPop += (1.0 - switchPop) * Float(min(1.0, dt * 8.0))

        dioramaPivot.eulerAngles.y = currentRotY + Float(sin(elapsed * 0.45) * 0.045)
        dioramaPivot.eulerAngles.x = currentRotX
        dioramaPivot.position.y = Float(0.28 + sin(elapsed * 1.15) * 0.07)
        dioramaPivot.scale = SCNVector3(switchPop, switchPop, switchPop)

        // Floating clouds drift
        for (idx, c) in clouds.enumerated() {
            var nx = Double(c.node.position.x) + dt * c.speed * (0.6 + env.windStrength * 2.1)
            if nx > 3.6 { nx = -3.6 }
            let ny = c.baseY + sin(elapsed * 0.9 + Double(idx)) * 0.08
            c.node.position.x = Float(nx)
            c.node.position.y = Float(ny)
            let sc = Float(c.scale * env.cloudScale)
            c.node.scale = SCNVector3(sc, sc, sc)
        }

        // Update active diorama world
        worlds[activeWorldID]?.update(dt: dt, elapsed: elapsed, env: env)
    }
}
