import SceneKit
import UIKit

// MARK: - SceneKit Builders Helpers

@inline(__always)
func v3(_ x: Double, _ y: Double, _ z: Double) -> SCNVector3 {
    SCNVector3(Float(x), Float(y), Float(z))
}

func pbrMaterial(
    color: UIColor,
    roughness: CGFloat = 0.78,
    metalness: CGFloat = 0.05,
    emission: UIColor? = nil,
    emissionIntensity: CGFloat = 1.0
) -> SCNMaterial {
    let m = SCNMaterial()
    m.lightingModel = .physicallyBased
    m.diffuse.contents = color
    m.roughness.contents = roughness
    m.metalness.contents = metalness
    if let emission {
        m.emission.contents = emission
        m.emission.intensity = emissionIntensity
    }
    return m
}

func makeGlowBillboard(color: UIColor, size: CGFloat) -> SCNNode {
    let plane = SCNPlane(width: size, height: size)
    let mat = SCNMaterial()
    mat.lightingModel = .constant
    mat.diffuse.contents = ProceduralTextures.radialGlowTexture(color: color)
    mat.blendMode = .add
    mat.writesToDepthBuffer = false
    mat.readsFromDepthBuffer = true
    plane.materials = [mat]
    let node = SCNNode(geometry: plane)
    let billboard = SCNBillboardConstraint()
    billboard.freeAxes = .all
    node.constraints = [billboard]
    return node
}

func makeDioramaSlab(
    size: CGFloat = 5.4,
    height: CGFloat = 0.52,
    topMat: SCNMaterial,
    sideColor: UIColor,
    bottomColor: UIColor
) -> SCNNode {
    let container = SCNNode()

    let mainBox = SCNBox(width: size, height: height, length: size, chamferRadius: 0.06)
    let sideMat = pbrMaterial(color: sideColor, roughness: 0.86, metalness: 0.05)
    let botMat = pbrMaterial(color: bottomColor, roughness: 0.92, metalness: 0.02)
    // SCNBox material order: front, right, back, left, top, bottom
    mainBox.materials = [sideMat, sideMat, sideMat, sideMat, topMat, botMat]
    let mainNode = SCNNode(geometry: mainBox)
    mainNode.position = v3(0, -Double(height) * 0.5, 0)
    mainNode.castsShadow = true
    container.addChildNode(mainNode)

    let plinth = SCNBox(width: size * 0.92, height: height * 0.42, length: size * 0.92, chamferRadius: 0.05)
    plinth.materials = [botMat]
    let plinthNode = SCNNode(geometry: plinth)
    plinthNode.position = v3(0, -Double(height) - Double(height) * 0.19, 0)
    container.addChildNode(plinthNode)

    return container
}

func makeSnowPine(scale: Double = 1.0) -> SCNNode {
    let g = SCNNode()
    let trunkGeo = SCNCylinder(radius: CGFloat(0.07 * scale), height: CGFloat(0.35 * scale))
    trunkGeo.radialSegmentCount = 6
    trunkGeo.materials = [pbrMaterial(color: UIColor(red: 0.30, green: 0.21, blue: 0.15, alpha: 1.0), roughness: 0.9)]
    let trunk = SCNNode(geometry: trunkGeo)
    trunk.position = v3(0, 0.17 * scale, 0)
    g.addChildNode(trunk)

    let greenMat = pbrMaterial(color: UIColor(red: 0.15, green: 0.29, blue: 0.27, alpha: 1.0), roughness: 0.85)
    let snowMat = pbrMaterial(color: UIColor(red: 0.91, green: 0.95, blue: 0.99, alpha: 1.0), roughness: 0.65)

    for i in 0..<3 {
        let r = (0.42 - Double(i) * 0.10) * scale
        let h = (0.52 - Double(i) * 0.06) * scale
        let y = (0.45 + Double(i) * 0.30) * scale
        let coneGeo = SCNCone(topRadius: 0.0, bottomRadius: CGFloat(r), height: CGFloat(h))
        coneGeo.radialSegmentCount = 7
        coneGeo.materials = [greenMat]
        let cone = SCNNode(geometry: coneGeo)
        cone.position = v3(0, y, 0)
        cone.castsShadow = true
        g.addChildNode(cone)

        let capGeo = SCNCone(topRadius: 0.0, bottomRadius: CGFloat(r * 0.72), height: CGFloat(h * 0.45))
        capGeo.radialSegmentCount = 7
        capGeo.materials = [snowMat]
        let cap = SCNNode(geometry: capGeo)
        cap.position = v3(0, y + h * 0.28, 0)
        g.addChildNode(cap)
    }
    return g
}

// MARK: - Protocol

protocol DioramaWorld: AnyObject {
    var worldID: DioramaWorldID { get }
    var root: SCNNode { get }
    func update(dt: Double, elapsed: Double, env: AtmosphereState)
    func triggerEasterEgg() -> String
}

private struct EmissiveBinding {
    let material: SCNMaterial
    let minIntensity: Double
    let maxIntensity: Double
}

private struct LightBinding {
    let light: SCNLight
    let maxIntensity: Double
}

// MARK: - World 1: Tokyo (Neon Rain Crossing)

final class TokyoDioramaWorld: DioramaWorld {
    let worldID: DioramaWorldID = .tokyo
    let root = SCNNode()

    private let roadMat: SCNMaterial
    private var emissives: [EmissiveBinding] = []
    private var glowNodes: [SCNNode] = []
    private var pointLights: [LightBinding] = []
    private var lanterns: [SCNNode] = []
    private var neonMats: [SCNMaterial] = []
    private var pedestrians: [(group: SCNNode, umbrella: SCNNode, baseX: Double, baseZ: Double, phase: Double)] = []
    private var neonPulse: Double = 0.0

    init() {
        roadMat = SCNMaterial()
        roadMat.lightingModel = .physicallyBased
        roadMat.diffuse.contents = ProceduralTextures.tokyoRoadTexture()
        roadMat.roughness.contents = CGFloat(0.55)
        roadMat.metalness.contents = CGFloat(0.15)

        let slab = makeDioramaSlab(
            topMat: roadMat,
            sideColor: UIColor(red: 0.08, green: 0.10, blue: 0.15, alpha: 1.0),
            bottomColor: UIColor(red: 0.05, green: 0.06, blue: 0.10, alpha: 1.0)
        )
        root.addChildNode(slab)

        buildNeonTower()
        buildIzakaya()
        buildCornerMidRise()
        addStreetLamp(x: -0.18, z: 0.18)
        addStreetLamp(x: 2.05, z: 0.18)
        addStreetLamp(x: -0.18, z: 2.20)
        buildCornerTree()
        buildPedestrians()
        addBounceLights()
    }

    private func buildNeonTower() {
        let tower = SCNNode()
        tower.position = v3(-1.35, 0, -1.35)

        let winImg = ProceduralTextures.windowGridTexture(
            cols: 4, rows: 5,
            baseColor: UIColor(red: 0.17, green: 0.19, blue: 0.28, alpha: 1.0),
            litColors: [
                UIColor(red: 1.0, green: 0.89, blue: 0.61, alpha: 1.0),
                UIColor(red: 1.0, green: 0.57, blue: 0.76, alpha: 1.0),
                UIColor(red: 0.50, green: 0.90, blue: 1.0, alpha: 1.0),
                UIColor(red: 1.0, green: 0.79, blue: 0.47, alpha: 1.0)
            ],
            litChance: 0.72, seed: 11
        )
        let towerMat = SCNMaterial()
        towerMat.lightingModel = .physicallyBased
        towerMat.diffuse.contents = winImg
        towerMat.emission.contents = winImg
        towerMat.emission.intensity = 0.85
        towerMat.roughness.contents = CGFloat(0.5)
        emissives.append(EmissiveBinding(material: towerMat, minIntensity: 0.08, maxIntensity: 1.1))

        let bodyGeo = SCNBox(width: 1.55, height: 2.55, length: 1.55, chamferRadius: 0.03)
        bodyGeo.materials = [towerMat]
        let body = SCNNode(geometry: bodyGeo)
        body.position = v3(0, 1.275, 0)
        body.castsShadow = true
        tower.addChildNode(body)

        // Roof cap, AC unit, water tank
        let cap = SCNNode(geometry: SCNBox(width: 1.64, height: 0.12, length: 1.64, chamferRadius: 0.02))
        cap.geometry?.materials = [pbrMaterial(color: UIColor(red: 0.14, green: 0.16, blue: 0.24, alpha: 1.0), roughness: 0.7)]
        cap.position = v3(0, 2.58, 0)
        tower.addChildNode(cap)

        let ac = SCNNode(geometry: SCNBox(width: 0.45, height: 0.28, length: 0.36, chamferRadius: 0.02))
        ac.geometry?.materials = [pbrMaterial(color: UIColor(red: 0.42, green: 0.45, blue: 0.56, alpha: 1.0), roughness: 0.6)]
        ac.position = v3(-0.35, 2.75, -0.35)
        tower.addChildNode(ac)

        let tank = SCNNode(geometry: SCNCylinder(radius: 0.24, height: 0.42))
        tank.geometry?.materials = [pbrMaterial(color: UIColor(red: 0.56, green: 0.60, blue: 0.70, alpha: 1.0), roughness: 0.45, metalness: 0.3)]
        tank.position = v3(0.35, 2.84, -0.25)
        tower.addChildNode(tank)

        // Rooftop TOKYO neon billboard
        let billImg = ProceduralTextures.neonSignTexture(
            text: "TOKYO",
            background: UIColor(red: 0.14, green: 0.04, blue: 0.14, alpha: 1.0),
            glowColor: UIColor(red: 1.0, green: 0.31, blue: 0.64, alpha: 1.0),
            vertical: false
        )
        let billMat = SCNMaterial()
        billMat.lightingModel = .physicallyBased
        billMat.diffuse.contents = billImg
        billMat.emission.contents = billImg
        billMat.emission.intensity = 1.6
        emissives.append(EmissiveBinding(material: billMat, minIntensity: 0.35, maxIntensity: 1.85))
        neonMats.append(billMat)
        let bill = SCNNode(geometry: SCNBox(width: 1.18, height: 0.42, length: 0.08, chamferRadius: 0.02))
        bill.geometry?.materials = [billMat]
        bill.position = v3(0, 2.95, 0.65)
        tower.addChildNode(bill)
        let billGlow = makeGlowBillboard(color: UIColor(red: 1.0, green: 0.31, blue: 0.64, alpha: 1.0), size: 1.3)
        billGlow.position = v3(0, 2.95, 0.74)
        tower.addChildNode(billGlow)
        glowNodes.append(billGlow)

        // Vertical Japanese neon signs
        let signs: [(String, UIColor, UIColor, SCNVector3, Float)] = [
            ("ラーメン", UIColor(red: 0.15, green: 0.04, blue: 0.08, alpha: 1.0), UIColor(red: 1.0, green: 0.32, blue: 0.53, alpha: 1.0), v3(0.88, 1.75, 0.42), 0),
            ("東京珈琲", UIColor(red: 0.03, green: 0.11, blue: 0.16, alpha: 1.0), UIColor(red: 0.20, green: 0.88, blue: 1.0, alpha: 1.0), v3(0.88, 1.15, -0.28), 0),
            ("居酒屋", UIColor(red: 0.16, green: 0.09, blue: 0.02, alpha: 1.0), UIColor(red: 1.0, green: 0.70, blue: 0.22, alpha: 1.0), v3(-0.25, 1.65, 0.88), Float.pi / 2)
        ]
        for (text, bg, fg, pos, rotY) in signs {
            let img = ProceduralTextures.neonSignTexture(text: text, background: bg, glowColor: fg, vertical: true)
            let mat = SCNMaterial()
            mat.lightingModel = .physicallyBased
            mat.diffuse.contents = img
            mat.emission.contents = img
            mat.emission.intensity = 1.6
            emissives.append(EmissiveBinding(material: mat, minIntensity: 0.25, maxIntensity: 1.9))
            neonMats.append(mat)
            let signNode = SCNNode(geometry: SCNBox(width: 0.10, height: 0.92, length: 0.34, chamferRadius: 0.02))
            signNode.geometry?.materials = [mat]
            signNode.position = pos
            signNode.eulerAngles.y = rotY
            tower.addChildNode(signNode)
            let halo = makeGlowBillboard(color: fg, size: 1.05)
            halo.position = pos
            tower.addChildNode(halo)
            glowNodes.append(halo)
        }

        // Ground ramen shop window & red awning
        let shopMat = pbrMaterial(
            color: UIColor(red: 1.0, green: 0.81, blue: 0.53, alpha: 1.0),
            roughness: 0.3,
            emission: UIColor(red: 1.0, green: 0.67, blue: 0.27, alpha: 1.0),
            emissionIntensity: 1.4
        )
        emissives.append(EmissiveBinding(material: shopMat, minIntensity: 0.25, maxIntensity: 1.6))
        let shopWin = SCNNode(geometry: SCNBox(width: 1.1, height: 0.48, length: 0.06, chamferRadius: 0.01))
        shopWin.geometry?.materials = [shopMat]
        shopWin.position = v3(0, 0.32, 0.78)
        tower.addChildNode(shopWin)

        let awning = SCNNode(geometry: SCNBox(width: 1.28, height: 0.10, length: 0.38, chamferRadius: 0.02))
        awning.geometry?.materials = [pbrMaterial(color: UIColor(red: 0.83, green: 0.29, blue: 0.23, alpha: 1.0), roughness: 0.7)]
        awning.position = v3(0, 0.62, 0.92)
        awning.eulerAngles.x = 0.28
        tower.addChildNode(awning)

        root.addChildNode(tower)
    }

    private func buildIzakaya() {
        let g = SCNNode()
        g.position = v3(-1.55, 0, 0.25)

        let body = SCNNode(geometry: SCNBox(width: 1.18, height: 0.85, length: 1.15, chamferRadius: 0.02))
        body.geometry?.materials = [pbrMaterial(color: UIColor(red: 0.30, green: 0.22, blue: 0.17, alpha: 1.0), roughness: 0.82)]
        body.position = v3(0, 0.425, 0)
        body.castsShadow = true
        g.addChildNode(body)

        let roofGeo = SCNPyramid(width: 1.52, height: 0.56, length: 1.48)
        roofGeo.materials = [pbrMaterial(color: UIColor(red: 0.15, green: 0.19, blue: 0.27, alpha: 1.0), roughness: 0.65)]
        let roof = SCNNode(geometry: roofGeo)
        roof.position = v3(0, 0.85, 0)
        roof.castsShadow = true
        g.addChildNode(roof)

        let shojiMat = pbrMaterial(
            color: UIColor(red: 1.0, green: 0.88, blue: 0.64, alpha: 1.0),
            roughness: 0.4,
            emission: UIColor(red: 1.0, green: 0.62, blue: 0.23, alpha: 1.0),
            emissionIntensity: 1.5
        )
        emissives.append(EmissiveBinding(material: shojiMat, minIntensity: 0.2, maxIntensity: 1.7))

        let sFront = SCNNode(geometry: SCNBox(width: 0.06, height: 0.42, length: 0.72, chamferRadius: 0.01))
        sFront.geometry?.materials = [shojiMat]
        sFront.position = v3(0.58, 0.32, 0)
        g.addChildNode(sFront)

        let sSide = SCNNode(geometry: SCNBox(width: 0.70, height: 0.42, length: 0.06, chamferRadius: 0.01))
        sSide.geometry?.materials = [shojiMat]
        sSide.position = v3(0, 0.32, 0.57)
        g.addChildNode(sSide)

        let lanternMat = pbrMaterial(
            color: UIColor(red: 1.0, green: 0.32, blue: 0.28, alpha: 1.0),
            roughness: 0.4,
            emission: UIColor(red: 1.0, green: 0.26, blue: 0.18, alpha: 1.0),
            emissionIntensity: 1.6
        )
        emissives.append(EmissiveBinding(material: lanternMat, minIntensity: 0.2, maxIntensity: 1.85))
        for zOff in [-0.28, 0.28] {
            let l = SCNNode(geometry: SCNSphere(radius: 0.085))
            l.geometry?.materials = [lanternMat]
            l.scale = v3(0.85, 1.25, 0.85)
            l.position = v3(0.68, 0.64, zOff)
            g.addChildNode(l)
            lanterns.append(l)
        }
        let halo = makeGlowBillboard(color: UIColor(red: 1.0, green: 0.52, blue: 0.20, alpha: 1.0), size: 1.15)
        halo.position = v3(0.72, 0.52, 0)
        g.addChildNode(halo)
        glowNodes.append(halo)

        root.addChildNode(g)
    }

    private func buildCornerMidRise() {
        let g = SCNNode()
        g.position = v3(1.65, 0, -1.65)
        let winImg = ProceduralTextures.windowGridTexture(
            cols: 3, rows: 4,
            baseColor: UIColor(red: 0.14, green: 0.16, blue: 0.24, alpha: 1.0),
            litColors: [
                UIColor(red: 0.55, green: 0.91, blue: 1.0, alpha: 1.0),
                UIColor(red: 1.0, green: 0.89, blue: 0.60, alpha: 1.0),
                UIColor(red: 1.0, green: 0.52, blue: 0.70, alpha: 1.0)
            ],
            litChance: 0.62, seed: 29
        )
        let mat = SCNMaterial()
        mat.lightingModel = .physicallyBased
        mat.diffuse.contents = winImg
        mat.emission.contents = winImg
        mat.emission.intensity = 0.75
        mat.roughness.contents = CGFloat(0.55)
        emissives.append(EmissiveBinding(material: mat, minIntensity: 0.06, maxIntensity: 0.95))

        let mesh = SCNNode(geometry: SCNBox(width: 1.15, height: 1.75, length: 1.15, chamferRadius: 0.03))
        mesh.geometry?.materials = [mat]
        mesh.position = v3(0, 0.875, 0)
        mesh.castsShadow = true
        g.addChildNode(mesh)

        // Glowing vending machine
        let vendMat = pbrMaterial(
            color: UIColor(red: 0.79, green: 0.96, blue: 1.0, alpha: 1.0),
            roughness: 0.25,
            emission: UIColor(red: 0.41, green: 0.87, blue: 1.0, alpha: 1.0),
            emissionIntensity: 1.4
        )
        emissives.append(EmissiveBinding(material: vendMat, minIntensity: 0.25, maxIntensity: 1.7))
        let vend = SCNNode(geometry: SCNBox(width: 0.26, height: 0.44, length: 0.16, chamferRadius: 0.02))
        vend.geometry?.materials = [vendMat]
        vend.position = v3(-0.35, 0.22, 0.66)
        g.addChildNode(vend)

        let halo = makeGlowBillboard(color: UIColor(red: 0.41, green: 0.87, blue: 1.0, alpha: 1.0), size: 0.65)
        halo.position = v3(-0.35, 0.26, 0.74)
        g.addChildNode(halo)
        glowNodes.append(halo)

        root.addChildNode(g)
    }

    private func addStreetLamp(x: Double, z: Double) {
        let pole = SCNNode(geometry: SCNCylinder(radius: 0.028, height: 1.05))
        pole.geometry?.materials = [pbrMaterial(color: UIColor(red: 0.11, green: 0.12, blue: 0.18, alpha: 1.0), roughness: 0.4, metalness: 0.5)]
        pole.position = v3(x, 0.525, z)
        root.addChildNode(pole)

        let bulbMat = pbrMaterial(
            color: UIColor(red: 1.0, green: 0.96, blue: 0.84, alpha: 1.0),
            roughness: 0.2,
            emission: UIColor(red: 1.0, green: 0.84, blue: 0.50, alpha: 1.0),
            emissionIntensity: 1.8
        )
        emissives.append(EmissiveBinding(material: bulbMat, minIntensity: 0.1, maxIntensity: 2.0))
        let bulb = SCNNode(geometry: SCNSphere(radius: 0.068))
        bulb.geometry?.materials = [bulbMat]
        bulb.position = v3(x, 1.05, z)
        root.addChildNode(bulb)

        let halo = makeGlowBillboard(color: UIColor(red: 1.0, green: 0.82, blue: 0.46, alpha: 1.0), size: 0.9)
        halo.position = v3(x, 1.05, z)
        root.addChildNode(halo)
        glowNodes.append(halo)
    }

    private func buildCornerTree() {
        let g = SCNNode()
        g.position = v3(-1.9, 0, 1.85)
        let trunk = SCNNode(geometry: SCNCylinder(radius: 0.065, height: 0.6))
        trunk.geometry?.materials = [pbrMaterial(color: UIColor(red: 0.27, green: 0.19, blue: 0.16, alpha: 1.0), roughness: 0.9)]
        trunk.position = v3(0, 0.3, 0)
        g.addChildNode(trunk)

        let folMat = pbrMaterial(color: UIColor(red: 0.85, green: 0.33, blue: 0.49, alpha: 1.0), roughness: 0.8)
        let blobs: [(Double, Double, Double, CGFloat)] = [(0, 0.78, 0, 0.35), (0.2, 0.65, 0.14, 0.24), (-0.2, 0.68, -0.1, 0.25)]
        for (bx, by, bz, r) in blobs {
            let sp = SCNNode(geometry: SCNSphere(radius: r))
            sp.geometry?.materials = [folMat]
            sp.position = v3(bx, by, bz)
            sp.castsShadow = true
            g.addChildNode(sp)
        }
        root.addChildNode(g)
    }

    private func buildPedestrians() {
        let configs: [(Double, Double, UIColor, UIColor, Double)] = [
            (0.70, 1.15, UIColor(red: 0.14, green: 0.16, blue: 0.24, alpha: 1.0), UIColor(red: 1.0, green: 0.30, blue: 0.43, alpha: 1.0), 0.0),
            (1.45, 0.85, UIColor(red: 0.18, green: 0.23, blue: 0.31, alpha: 1.0), UIColor(red: 1.0, green: 0.82, blue: 0.40, alpha: 1.0), 2.1),
            (-0.65, 1.35, UIColor(red: 0.20, green: 0.16, blue: 0.25, alpha: 1.0), UIColor(red: 0.30, green: 0.79, blue: 0.94, alpha: 1.0), 4.0)
        ]
        for (px, pz, coat, umbCol, phase) in configs {
            let pg = SCNNode()
            pg.position = v3(px, 0, pz)
            let body = SCNNode(geometry: SCNCapsule(capRadius: 0.06, height: 0.26))
            body.geometry?.materials = [pbrMaterial(color: coat, roughness: 0.8)]
            body.position = v3(0, 0.14, 0)
            pg.addChildNode(body)

            let head = SCNNode(geometry: SCNSphere(radius: 0.055))
            head.geometry?.materials = [pbrMaterial(color: UIColor(red: 0.95, green: 0.82, blue: 0.75, alpha: 1.0), roughness: 0.7)]
            head.position = v3(0, 0.30, 0)
            pg.addChildNode(head)

            let umbGeo = SCNCone(topRadius: 0.0, bottomRadius: 0.19, height: 0.10)
            umbGeo.radialSegmentCount = 8
            umbGeo.materials = [pbrMaterial(color: umbCol, roughness: 0.45, emission: umbCol, emissionIntensity: 0.18)]
            let umb = SCNNode(geometry: umbGeo)
            umb.position = v3(0, 0.42, 0)
            pg.addChildNode(umb)

            root.addChildNode(pg)
            pedestrians.append((pg, umb, px, pz, phase))
        }
    }

    private func addBounceLights() {
        let configs: [(SCNVector3, UIColor, Double)] = [
            (v3(-0.2, 2.0, -0.2), UIColor(red: 1.0, green: 0.36, blue: 0.66, alpha: 1.0), 170),
            (v3(-0.6, 0.8, 0.8), UIColor(red: 1.0, green: 0.67, blue: 0.27, alpha: 1.0), 155),
            (v3(1.2, 0.9, -0.5), UIColor(red: 0.23, green: 0.84, blue: 1.0, alpha: 1.0), 130)
        ]
        for (pos, color, maxInt) in configs {
            let light = SCNLight()
            light.type = .omni
            light.color = color
            light.intensity = CGFloat(maxInt)
            light.attenuationStartDistance = 0.3
            light.attenuationEndDistance = 4.6
            let node = SCNNode()
            node.light = light
            node.position = pos
            root.addChildNode(node)
            pointLights.append(LightBinding(light: light, maxIntensity: maxInt))
        }
    }

    func update(dt: Double, elapsed: Double, env: AtmosphereState) {
        let isWet = env.weather == .rain || env.weather == .gale
        roadMat.roughness.contents = CGFloat(isWet ? 0.32 : 0.66)
        roadMat.metalness.contents = CGFloat(isWet ? 0.16 : 0.06)

        if neonPulse > 0 { neonPulse = max(0, neonPulse - dt * 1.6) }
        let boost = 1.0 + neonPulse * 0.75

        for item in emissives {
            let v = item.minIntensity + (item.maxIntensity - item.minIntensity) * env.nightFactor
            item.material.emission.intensity = CGFloat(v * 0.75 * boost)
        }
        let haloOpacity = CGFloat(min(0.45, (0.05 + env.nightFactor * 0.34) * boost))
        for halo in glowNodes {
            halo.opacity = haloOpacity
        }
        for pl in pointLights {
            pl.light.intensity = CGFloat(pl.maxIntensity * env.nightFactor * boost)
        }
        for (idx, l) in lanterns.enumerated() {
            l.eulerAngles.z = Float(sin(elapsed * 2.5 + Double(idx)) * (0.08 + env.windStrength * 0.24))
        }
        let showUmb = env.weather != .clear
        for p in pedestrians {
            let target: Float = showUmb ? 1.0 : 0.01
            let cur = p.umbrella.scale.x
            let next = cur + (target - cur) * Float(min(1.0, dt * 6.0))
            p.umbrella.scale = SCNVector3(next, next, next)
            p.group.position = v3(p.baseX + sin(elapsed * 0.45 + p.phase) * 0.22, abs(sin(elapsed * 4.5 + p.phase)) * 0.02, p.baseZ)
        }
    }

    func triggerEasterEgg() -> String {
        neonPulse = 1.0
        return L10n.string("Neon overdrive! Tokyo lights pulsed")
    }
}

// MARK: - World 2: Zermatt (Alpine Snow Cabin)

final class ZermattDioramaWorld: DioramaWorld {
    let worldID: DioramaWorldID = .zermatt
    let root = SCNNode()

    private var emissives: [EmissiveBinding] = []
    private var glowNodes: [SCNNode] = []
    private var pointLights: [LightBinding] = []
    private var pines: [SCNNode] = []
    private var smokePuffs: [(node: SCNNode, age: Double, speed: Double)] = []
    private var chimneyOrigin = v3(0.15, 1.82, 0.22)
    private var stokeBoost: Double = 0.0

    init() {
        let snowMat = pbrMaterial(color: UIColor(red: 0.90, green: 0.94, blue: 0.98, alpha: 1.0), roughness: 0.70, metalness: 0.02)
        let slab = makeDioramaSlab(
            topMat: snowMat,
            sideColor: UIColor(red: 0.16, green: 0.20, blue: 0.30, alpha: 1.0),
            bottomColor: UIColor(red: 0.09, green: 0.11, blue: 0.18, alpha: 1.0)
        )
        root.addChildNode(slab)

        buildMountain(snowMat: snowMat)
        buildChalet(snowMat: snowMat)
        buildPines()
        buildSnowmanAndFence(snowMat: snowMat)
        buildSmokePuffs()
    }

    private func buildMountain(snowMat: SCNMaterial) {
        let g = SCNNode()
        g.position = v3(-1.1, 0, -1.25)
        let rockMat = pbrMaterial(color: UIColor(red: 0.36, green: 0.42, blue: 0.54, alpha: 1.0), roughness: 0.9)

        let mainGeo = SCNCone(topRadius: 0.0, bottomRadius: 1.75, height: 2.75)
        mainGeo.radialSegmentCount = 6
        mainGeo.materials = [rockMat]
        let main = SCNNode(geometry: mainGeo)
        main.position = v3(0, 1.32, 0)
        main.eulerAngles.y = 0.4
        main.castsShadow = true
        g.addChildNode(main)

        let capGeo = SCNCone(topRadius: 0.0, bottomRadius: 1.06, height: 1.50)
        capGeo.radialSegmentCount = 6
        capGeo.materials = [snowMat]
        let cap = SCNNode(geometry: capGeo)
        cap.position = v3(0, 1.98, 0)
        cap.eulerAngles.y = 0.4
        g.addChildNode(cap)

        let subGeo = SCNCone(topRadius: 0.0, bottomRadius: 1.15, height: 1.85)
        subGeo.radialSegmentCount = 5
        subGeo.materials = [rockMat]
        let sub = SCNNode(geometry: subGeo)
        sub.position = v3(1.25, 0.88, 0.25)
        sub.eulerAngles.y = 1.1
        sub.castsShadow = true
        g.addChildNode(sub)

        let subCapGeo = SCNCone(topRadius: 0.0, bottomRadius: 0.66, height: 0.95)
        subCapGeo.radialSegmentCount = 5
        subCapGeo.materials = [snowMat]
        let subCap = SCNNode(geometry: subCapGeo)
        subCap.position = v3(1.25, 1.36, 0.25)
        subCap.eulerAngles.y = 1.1
        g.addChildNode(subCap)

        root.addChildNode(g)
    }

    private func buildChalet(snowMat: SCNMaterial) {
        let cabin = SCNNode()
        cabin.position = v3(0.45, 0, 0.45)
        cabin.eulerAngles.y = -0.35

        let timberMat = pbrMaterial(color: UIColor(red: 0.54, green: 0.34, blue: 0.22, alpha: 1.0), roughness: 0.82)
        let darkWoodMat = pbrMaterial(color: UIColor(red: 0.30, green: 0.18, blue: 0.12, alpha: 1.0), roughness: 0.88)

        let walls = SCNNode(geometry: SCNBox(width: 1.48, height: 0.90, length: 1.18, chamferRadius: 0.02))
        walls.geometry?.materials = [timberMat]
        walls.position = v3(0, 0.45, 0)
        walls.castsShadow = true
        cabin.addChildNode(walls)

        let snowRoofMat = pbrMaterial(
            color: UIColor(red: 0.95, green: 0.97, blue: 1.0, alpha: 1.0),
            roughness: 0.65,
            metalness: 0.0,
            emission: UIColor(red: 0.72, green: 0.78, blue: 0.94, alpha: 1.0),
            emissionIntensity: 0.18
        )
        for side in [-1.0, 1.0] {
            let panel = SCNNode(geometry: SCNBox(width: 1.70, height: 0.08, length: 0.86, chamferRadius: 0.02))
            panel.geometry?.materials = [darkWoodMat]
            panel.position = v3(0, 1.04, side * 0.36)
            panel.eulerAngles.x = Float(side * 0.62)
            panel.castsShadow = true
            cabin.addChildNode(panel)

            let roofSnow = SCNNode(geometry: SCNBox(width: 1.78, height: 0.14, length: 0.94, chamferRadius: 0.05))
            roofSnow.geometry?.materials = [snowRoofMat]
            roofSnow.position = v3(0, 1.15, side * 0.39)
            roofSnow.eulerAngles.x = Float(side * 0.62)
            cabin.addChildNode(roofSnow)
        }

        // Stone chimney
        let chimney = SCNNode(geometry: SCNBox(width: 0.28, height: 0.72, length: 0.28, chamferRadius: 0.02))
        chimney.geometry?.materials = [pbrMaterial(color: UIColor(red: 0.36, green: 0.38, blue: 0.44, alpha: 1.0), roughness: 0.92)]
        chimney.position = v3(-0.42, 1.40, -0.18)
        chimney.castsShadow = true
        cabin.addChildNode(chimney)

        // Warm hearth windows
        let winGlowMat = pbrMaterial(
            color: UIColor(red: 1.0, green: 0.90, blue: 0.66, alpha: 1.0),
            roughness: 0.25,
            emission: UIColor(red: 1.0, green: 0.62, blue: 0.18, alpha: 1.0),
            emissionIntensity: 1.7
        )
        emissives.append(EmissiveBinding(material: winGlowMat, minIntensity: 0.45, maxIntensity: 2.0))

        for x in [-0.40, 0.36] {
            let frame = SCNNode(geometry: SCNBox(width: 0.36, height: 0.34, length: 0.06, chamferRadius: 0.01))
            frame.geometry?.materials = [darkWoodMat]
            frame.position = v3(x, 0.48, 0.59)
            cabin.addChildNode(frame)

            let pane = SCNNode(geometry: SCNBox(width: 0.28, height: 0.26, length: 0.07, chamferRadius: 0.01))
            pane.geometry?.materials = [winGlowMat]
            pane.position = v3(x, 0.48, 0.60)
            cabin.addChildNode(pane)
        }

        let sidePane = SCNNode(geometry: SCNBox(width: 0.07, height: 0.32, length: 0.48, chamferRadius: 0.01))
        sidePane.geometry?.materials = [winGlowMat]
        sidePane.position = v3(0.75, 0.48, 0)
        cabin.addChildNode(sidePane)

        let door = SCNNode(geometry: SCNBox(width: 0.26, height: 0.50, length: 0.07, chamferRadius: 0.01))
        door.geometry?.materials = [darkWoodMat]
        door.position = v3(-0.02, 0.25, 0.59)
        cabin.addChildNode(door)

        let frontHalo = makeGlowBillboard(color: UIColor(red: 1.0, green: 0.67, blue: 0.24, alpha: 1.0), size: 1.15)
        frontHalo.position = v3(0, 0.52, 0.78)
        cabin.addChildNode(frontHalo)
        glowNodes.append(frontHalo)

        let hearthLight = SCNLight()
        hearthLight.type = .omni
        hearthLight.color = UIColor(red: 1.0, green: 0.64, blue: 0.24, alpha: 1.0)
        hearthLight.intensity = 220
        hearthLight.attenuationStartDistance = 0.4
        hearthLight.attenuationEndDistance = 4.6
        let lightNode = SCNNode()
        lightNode.light = hearthLight
        lightNode.position = v3(0.2, 0.65, 1.05)
        cabin.addChildNode(lightNode)
        pointLights.append(LightBinding(light: hearthLight, maxIntensity: 240))

        // Calculate chimney top in root coordinates
        let angle = -0.35
        let rx = -0.42 * cos(angle) - (-0.18) * sin(angle)
        let rz = -0.42 * sin(angle) + (-0.18) * cos(angle)
        chimneyOrigin = v3(0.45 + rx, 1.82, 0.45 + rz)

        root.addChildNode(cabin)
    }

    private func buildPines() {
        let coords: [(Double, Double, Double)] = [
            (-1.95, 0.35, 1.0), (-1.40, 1.25, 0.85), (-2.05, 1.45, 0.72),
            (1.95, -0.55, 1.05), (2.10, 0.35, 0.82), (1.65, 1.70, 0.78),
            (0.45, -1.75, 0.90), (-0.10, 1.85, 0.68)
        ]
        for (x, z, sc) in coords {
            let p = makeSnowPine(scale: sc)
            p.position = v3(x, 0, z)
            root.addChildNode(p)
            pines.append(p)
        }
    }

    private func buildSnowmanAndFence(snowMat: SCNMaterial) {
        let sm = SCNNode()
        sm.position = v3(-0.55, 0, 1.50)

        let b1 = SCNNode(geometry: SCNSphere(radius: 0.18))
        b1.geometry?.materials = [snowMat]
        b1.position = v3(0, 0.16, 0)
        sm.addChildNode(b1)

        let b2 = SCNNode(geometry: SCNSphere(radius: 0.125))
        b2.geometry?.materials = [snowMat]
        b2.position = v3(0, 0.39, 0)
        sm.addChildNode(b2)

        let scarf = SCNNode(geometry: SCNTorus(ringRadius: 0.11, pipeRadius: 0.028))
        scarf.geometry?.materials = [pbrMaterial(color: UIColor(red: 0.90, green: 0.22, blue: 0.27, alpha: 1.0), roughness: 0.7)]
        scarf.position = v3(0, 0.29, 0)
        sm.addChildNode(scarf)

        let nose = SCNNode(geometry: SCNCone(topRadius: 0.0, bottomRadius: 0.025, height: 0.10))
        nose.geometry?.materials = [pbrMaterial(color: UIColor(red: 1.0, green: 0.48, blue: 0.16, alpha: 1.0), roughness: 0.6)]
        nose.eulerAngles.x = Float.pi / 2
        nose.position = v3(0, 0.39, 0.14)
        sm.addChildNode(nose)
        root.addChildNode(sm)

        let fenceMat = pbrMaterial(color: UIColor(red: 0.36, green: 0.25, blue: 0.19, alpha: 1.0), roughness: 0.9)
        for i in 0..<5 {
            let post = SCNNode(geometry: SCNBox(width: 0.06, height: 0.32, length: 0.06, chamferRadius: 0.01))
            post.geometry?.materials = [fenceMat]
            post.position = v3(-1.7 + Double(i) * 0.42, 0.16, 2.05)
            root.addChildNode(post)
        }
        let rail = SCNNode(geometry: SCNBox(width: 1.75, height: 0.045, length: 0.04, chamferRadius: 0.01))
        rail.geometry?.materials = [fenceMat]
        rail.position = v3(-0.86, 0.23, 2.05)
        root.addChildNode(rail)
    }

    private func buildSmokePuffs() {
        for i in 0..<8 {
            let sp = SCNSphere(radius: 0.11)
            sp.segmentCount = 10
            sp.materials = [pbrMaterial(color: UIColor(red: 0.86, green: 0.90, blue: 0.96, alpha: 1.0), roughness: 1.0)]
            let node = SCNNode(geometry: sp)
            root.addChildNode(node)
            smokePuffs.append((node, Double(i) / 8.0, 0.25 + Double(i % 3) * 0.04))
        }
    }

    func update(dt: Double, elapsed: Double, env: AtmosphereState) {
        if stokeBoost > 0 { stokeBoost = max(0, stokeBoost - dt * 0.7) }
        let glowFactor = max(0.45, env.nightFactor) + stokeBoost * 0.85
        let flicker = 1.0 + sin(elapsed * 7.5) * 0.04 + cos(elapsed * 13.0) * 0.03

        for item in emissives {
            let v = item.minIntensity + (item.maxIntensity - item.minIntensity) * glowFactor
            item.material.emission.intensity = CGFloat(v * flicker)
        }
        for halo in glowNodes {
            halo.opacity = CGFloat(min(0.42, (0.16 + glowFactor * 0.24) * flicker))
        }
        for pl in pointLights {
            pl.light.intensity = CGFloat(pl.maxIntensity * glowFactor * flicker)
        }

        for idx in smokePuffs.indices {
            smokePuffs[idx].age += dt * smokePuffs[idx].speed * (1.0 + stokeBoost * 1.4)
            if smokePuffs[idx].age > 1.0 { smokePuffs[idx].age -= 1.0 }
            let a = smokePuffs[idx].age
            let puff = smokePuffs[idx].node
            puff.position = v3(
                Double(chimneyOrigin.x) + a * (0.45 + env.windStrength * 0.85) + sin(elapsed * 2.0 + a * 6.0) * 0.08,
                Double(chimneyOrigin.y) + a * 1.35,
                Double(chimneyOrigin.z) - a * 0.25
            )
            let sc = Float(0.6 + a * 1.5)
            puff.scale = SCNVector3(sc, sc, sc)
            puff.opacity = CGFloat(sin(a * .pi) * (0.46 + stokeBoost * 0.32))
        }

        for (idx, p) in pines.enumerated() {
            p.eulerAngles.z = Float(sin(elapsed * 1.6 + Double(idx) * 1.2) * (0.02 + env.windStrength * 0.09))
        }
    }

    func triggerEasterEgg() -> String {
        stokeBoost = 1.0
        return L10n.string("Fireplace stoked! Cozy warmth rising")
    }
}

// MARK: - World 3: Peggy's Cove (Storm Lighthouse)

final class PeggysCoveDioramaWorld: DioramaWorld {
    let worldID: DioramaWorldID = .peggysCove
    let root = SCNNode()

    private var emissives: [EmissiveBinding] = []
    private var glowNodes: [SCNNode] = []
    private var pointLights: [LightBinding] = []
    private let beamRig = SCNNode()
    private let beamMat = SCNMaterial()
    private let boat = SCNNode()
    private var waveRibbons: [(node: SCNNode, baseY: Double, phase: Double)] = []
    private var waterTopMat: SCNMaterial
    private var hornFlash: Double = 0.0

    init() {
        waterTopMat = pbrMaterial(color: UIColor(red: 0.09, green: 0.28, blue: 0.46, alpha: 1.0), roughness: 0.22, metalness: 0.35)
        let slab = makeDioramaSlab(
            height: 0.56,
            topMat: waterTopMat,
            sideColor: UIColor(red: 0.05, green: 0.13, blue: 0.22, alpha: 1.0),
            bottomColor: UIColor(red: 0.03, green: 0.08, blue: 0.14, alpha: 1.0)
        )
        root.addChildNode(slab)

        buildWaves()
        buildHeadland()
        buildLighthouse()
        buildCottageAndBoat()
    }

    private func buildWaves() {
        // Sculpted layered low-poly ocean swells + crisp shoreline seafoam
        let deepWaveMat = pbrMaterial(color: UIColor(red: 0.10, green: 0.35, blue: 0.58, alpha: 0.92), roughness: 0.34, metalness: 0.18)
        let foamMat = pbrMaterial(color: UIColor(red: 0.76, green: 0.89, blue: 0.98, alpha: 0.68), roughness: 0.55, metalness: 0.05)
        let swells: [(Double, Double, Double, Double, Double)] = [
            (0.95, 0.05, 0.25, 2.2, 1.35),
            (1.35, 0.06, 1.45, 2.1, 1.25),
            (-0.20, 0.05, 1.70, 2.3, 1.15),
            (1.55, 0.05, -0.95, 1.8, 1.30)
        ]
        for (idx, (x, y, z, sx, sz)) in swells.enumerated() {
            let geo = SCNSphere(radius: 0.72)
            geo.segmentCount = 12
            geo.materials = [deepWaveMat]
            let swell = SCNNode(geometry: geo)
            swell.position = v3(x, y, z)
            swell.scale = v3(sx, 0.14, sz)
            root.addChildNode(swell)
            waveRibbons.append((swell, y, Double(idx) * 1.4))
        }
        // Subtle foam crests around coastal headland rocks
        for (idx, (fx, fz)) in [(0.15, 0.15), (-0.45, 0.85), (0.85, -0.85), (-0.95, 1.45)].enumerated() {
            let ring = SCNTorus(ringRadius: 0.42, pipeRadius: 0.032)
            ring.materials = [foamMat]
            let fNode = SCNNode(geometry: ring)
            fNode.position = v3(fx, 0.04, fz)
            fNode.scale = v3(1.2, 0.4, 0.9)
            root.addChildNode(fNode)
            waveRibbons.append((fNode, 0.04, Double(idx) * 1.8 + 0.5))
        }
    }

    private func buildHeadland() {
        let rockMat = pbrMaterial(color: UIColor(red: 0.28, green: 0.33, blue: 0.40, alpha: 1.0), roughness: 0.88)
        let grassMat = pbrMaterial(color: UIColor(red: 0.36, green: 0.54, blue: 0.26, alpha: 1.0), roughness: 0.85)

        let blocks: [(Double, Double, Double, CGFloat, CGFloat, CGFloat, SCNMaterial)] = [
            (-1.35, 0.34, -1.25, 2.50, 0.72, 2.50, rockMat),
            (-1.45, 0.72, -1.35, 2.15, 0.18, 2.15, grassMat),
            (-1.90, 0.25, 0.45, 1.45, 0.55, 1.40, rockMat),
            (-1.95, 0.54, 0.45, 1.25, 0.14, 1.20, grassMat),
            (-0.10, 0.20, -1.85, 1.35, 0.48, 1.30, rockMat),
            (-0.10, 0.46, -1.85, 1.15, 0.12, 1.10, grassMat)
        ]
        for (x, y, z, w, h, d, m) in blocks {
            let b = SCNNode(geometry: SCNBox(width: w, height: h, length: d, chamferRadius: 0.05))
            b.geometry?.materials = [m]
            b.position = v3(x, y, z)
            b.castsShadow = true
            root.addChildNode(b)
        }

        let boulders: [(Double, Double, Double, CGFloat)] = [
            (0.18, 0.16, -0.35, 0.34), (-0.50, 0.18, 0.55, 0.40),
            (0.85, 0.12, -1.15, 0.30), (1.25, 0.10, 0.65, 0.26),
            (0.30, 0.09, 1.45, 0.24), (-1.10, 0.15, 1.35, 0.32)
        ]
        for (x, y, z, r) in boulders {
            let sp = SCNSphere(radius: r)
            sp.segmentCount = 8
            sp.materials = [rockMat]
            let node = SCNNode(geometry: sp)
            node.position = v3(x, y, z)
            node.scale = v3(1.2, 0.72, 1.1)
            root.addChildNode(node)
        }
    }

    private func buildLighthouse() {
        let lh = SCNNode()
        lh.position = v3(-0.95, 0.80, -1.05)

        let towerGeo = SCNCone(topRadius: 0.24, bottomRadius: 0.38, height: 1.75)
        towerGeo.radialSegmentCount = 12
        let stripeMat = SCNMaterial()
        stripeMat.lightingModel = .physicallyBased
        stripeMat.diffuse.contents = ProceduralTextures.lighthouseStripeTexture()
        stripeMat.roughness.contents = CGFloat(0.55)
        towerGeo.materials = [stripeMat]
        let tower = SCNNode(geometry: towerGeo)
        tower.position = v3(0, 0.875, 0)
        tower.castsShadow = true
        lh.addChildNode(tower)

        let deck = SCNNode(geometry: SCNCylinder(radius: 0.31, height: 0.10))
        deck.geometry?.materials = [pbrMaterial(color: UIColor(red: 0.12, green: 0.16, blue: 0.21, alpha: 1.0), roughness: 0.6)]
        deck.position = v3(0, 1.78, 0)
        lh.addChildNode(deck)

        let beaconMat = pbrMaterial(
            color: UIColor(red: 1.0, green: 0.98, blue: 0.88, alpha: 1.0),
            roughness: 0.1,
            emission: UIColor(red: 1.0, green: 0.91, blue: 0.60, alpha: 1.0),
            emissionIntensity: 2.2
        )
        emissives.append(EmissiveBinding(material: beaconMat, minIntensity: 0.9, maxIntensity: 2.5))
        let lanternRoom = SCNNode(geometry: SCNCylinder(radius: 0.21, height: 0.30))
        lanternRoom.geometry?.materials = [beaconMat]
        lanternRoom.position = v3(0, 1.98, 0)
        lh.addChildNode(lanternRoom)

        let cupola = SCNNode(geometry: SCNCone(topRadius: 0.0, bottomRadius: 0.25, height: 0.34))
        cupola.geometry?.materials = [pbrMaterial(color: UIColor(red: 0.85, green: 0.24, blue: 0.24, alpha: 1.0), roughness: 0.5)]
        cupola.position = v3(0, 2.28, 0)
        lh.addChildNode(cupola)

        // Dual Rotating Volumetric Spotlight Beam!
        beamRig.position = v3(0, 1.98, 0)
        beamMat.lightingModel = .constant
        beamMat.diffuse.contents = ProceduralTextures.beamGradientTexture()
        beamMat.blendMode = .add
        beamMat.isDoubleSided = true
        beamMat.writesToDepthBuffer = false

        for dir in [-1.0, 1.0] {
            let coneGeo = SCNCone(topRadius: 0.08, bottomRadius: 0.72, height: 3.5)
            coneGeo.radialSegmentCount = 16
            coneGeo.materials = [beamMat]
            let cone = SCNNode(geometry: coneGeo)
            cone.eulerAngles.z = Float(dir * Double.pi / 2.0)
            cone.position = v3(dir * 1.80, 0, 0)
            beamRig.addChildNode(cone)
        }
        lh.addChildNode(beamRig)

        let beaconGlow = makeGlowBillboard(color: UIColor(red: 1.0, green: 0.95, blue: 0.69, alpha: 1.0), size: 1.45)
        beaconGlow.position = v3(0, 1.98, 0)
        lh.addChildNode(beaconGlow)
        glowNodes.append(beaconGlow)

        let light = SCNLight()
        light.type = .omni
        light.color = UIColor(red: 1.0, green: 0.94, blue: 0.70, alpha: 1.0)
        light.intensity = 220
        light.attenuationStartDistance = 0.5
        light.attenuationEndDistance = 6.0
        let lNode = SCNNode()
        lNode.light = light
        lNode.position = v3(0, 2.0, 0)
        lh.addChildNode(lNode)
        pointLights.append(LightBinding(light: light, maxIntensity: 240))

        root.addChildNode(lh)
    }

    private func buildCottageAndBoat() {
        let cot = SCNNode()
        cot.position = v3(-1.85, 0.62, 0.25)
        cot.eulerAngles.y = 0.25

        let walls = SCNNode(geometry: SCNBox(width: 0.86, height: 0.52, length: 0.70, chamferRadius: 0.02))
        walls.geometry?.materials = [pbrMaterial(color: UIColor(red: 0.93, green: 0.91, blue: 0.86, alpha: 1.0), roughness: 0.78)]
        walls.position = v3(0, 0.26, 0)
        cot.addChildNode(walls)

        let roof = SCNNode(geometry: SCNPyramid(width: 0.98, height: 0.42, length: 0.82))
        roof.geometry?.materials = [pbrMaterial(color: UIColor(red: 0.78, green: 0.23, blue: 0.21, alpha: 1.0), roughness: 0.6)]
        roof.position = v3(0, 0.52, 0)
        cot.addChildNode(roof)

        let winMat = pbrMaterial(
            color: UIColor(red: 1.0, green: 0.88, blue: 0.60, alpha: 1.0),
            roughness: 0.3,
            emission: UIColor(red: 1.0, green: 0.67, blue: 0.22, alpha: 1.0),
            emissionIntensity: 1.6
        )
        emissives.append(EmissiveBinding(material: winMat, minIntensity: 0.3, maxIntensity: 1.85))
        let win = SCNNode(geometry: SCNBox(width: 0.24, height: 0.20, length: 0.06, chamferRadius: 0.01))
        win.geometry?.materials = [winMat]
        win.position = v3(0.12, 0.26, 0.35)
        cot.addChildNode(win)

        let halo = makeGlowBillboard(color: UIColor(red: 1.0, green: 0.67, blue: 0.22, alpha: 1.0), size: 0.8)
        halo.position = v3(0.12, 0.28, 0.44)
        cot.addChildNode(halo)
        glowNodes.append(halo)
        root.addChildNode(cot)

        // Moored Fishing Boat
        boat.position = v3(1.25, 0.18, 1.35)
        let hull = SCNNode(geometry: SCNBox(width: 0.42, height: 0.14, length: 0.78, chamferRadius: 0.04))
        hull.geometry?.materials = [pbrMaterial(color: UIColor(red: 0.79, green: 0.29, blue: 0.22, alpha: 1.0), roughness: 0.65)]
        boat.addChildNode(hull)
        let cabin = SCNNode(geometry: SCNBox(width: 0.28, height: 0.18, length: 0.30, chamferRadius: 0.02))
        cabin.geometry?.materials = [pbrMaterial(color: UIColor(red: 0.95, green: 0.93, blue: 0.88, alpha: 1.0), roughness: 0.6)]
        cabin.position = v3(0, 0.15, -0.05)
        boat.addChildNode(cabin)
        root.addChildNode(boat)
    }

    func update(dt: Double, elapsed: Double, env: AtmosphereState) {
        if hornFlash > 0 { hornFlash = max(0, hornFlash - dt * 1.3) }

        beamRig.eulerAngles.y += Float(dt * (0.95 + hornFlash * 2.5))
        let beamAlpha = min(1.0, 0.24 + max(env.nightFactor, env.weather == .gale ? 0.72 : 0.1) * 0.65 + hornFlash * 0.35)
        beamRig.opacity = CGFloat(beamAlpha)

        let waveAmp = 0.045 + env.windStrength * 0.10
        let waveSpd = 2.0 + env.windStrength * 2.3
        for w in waveRibbons {
            let y = w.baseY + sin(elapsed * waveSpd + w.phase) * waveAmp
            w.node.position.y = Float(y)
            w.node.eulerAngles.x = Float(cos(elapsed * waveSpd + w.phase) * waveAmp * 0.9)
        }

        boat.position.y = Float(0.16 + sin(elapsed * waveSpd + 1.2) * waveAmp * 1.2)
        boat.eulerAngles.z = Float(sin(elapsed * waveSpd * 1.1) * (0.10 + env.windStrength * 0.22))
        boat.eulerAngles.x = Float(cos(elapsed * waveSpd * 0.9) * (0.08 + env.windStrength * 0.16))

        let boost = 1.0 + hornFlash * 1.1
        for item in emissives {
            let v = item.minIntensity + (item.maxIntensity - item.minIntensity) * env.nightFactor
            item.material.emission.intensity = CGFloat(v * boost)
        }
        for pl in pointLights {
            pl.light.intensity = CGFloat(pl.maxIntensity * max(0.45, env.nightFactor) * boost)
        }
        for halo in glowNodes {
            halo.opacity = CGFloat(min(0.45, (0.18 + env.nightFactor * 0.26) * boost))
        }
    }

    func triggerEasterEgg() -> String {
        hornFlash = 1.0
        return L10n.string("Foghorn & beacon pulse! Hold fast!")
    }
}

// MARK: - World 4: Kyoto (Sakura Shrine Pond)

final class KyotoDioramaWorld: DioramaWorld {
    let worldID: DioramaWorldID = .kyoto
    let root = SCNNode()

    private var emissives: [EmissiveBinding] = []
    private var glowNodes: [SCNNode] = []
    private var pointLights: [LightBinding] = []
    private var koiList: [(node: SCNNode, radius: Double, speed: Double, offset: Double)] = []
    private var petals: [(node: SCNNode, x: Double, y: Double, z: Double, speed: Double, phase: Double)] = []
    private var fireflies: [(node: SCNNode, phase: Double, radius: Double, yBase: Double)] = []
    private var sakuraTrees: [SCNNode] = []
    private var petalBurst: Double = 0.0

    init() {
        let mossMat = pbrMaterial(color: UIColor(red: 0.37, green: 0.50, blue: 0.32, alpha: 1.0), roughness: 0.86)
        let slab = makeDioramaSlab(
            topMat: mossMat,
            sideColor: UIColor(red: 0.23, green: 0.24, blue: 0.28, alpha: 1.0),
            bottomColor: UIColor(red: 0.13, green: 0.14, blue: 0.18, alpha: 1.0)
        )
        root.addChildNode(slab)

        buildKoiPond()
        buildPavilion()
        buildToriiAndLantern()
        buildSakuraTreesAndParticles()
    }

    private func buildKoiPond() {
        let pondGeo = SCNCylinder(radius: 1.52, height: 0.06)
        pondGeo.radialSegmentCount = 24
        pondGeo.materials = [pbrMaterial(color: UIColor(red: 0.18, green: 0.55, blue: 0.62, alpha: 0.90), roughness: 0.14, metalness: 0.25)]
        let pond = SCNNode(geometry: pondGeo)
        pond.position = v3(0.85, 0.02, 0.85)
        pond.scale = v3(1.05, 1.0, 0.88)
        root.addChildNode(pond)

        let stoneMat = pbrMaterial(color: UIColor(red: 0.50, green: 0.52, blue: 0.56, alpha: 1.0), roughness: 0.9)
        for i in 0..<16 {
            let ang = (Double(i) / 16.0) * Double.pi * 2.0
            let sp = SCNSphere(radius: CGFloat(0.16 + Double(i % 3) * 0.035))
            sp.segmentCount = 8
            sp.materials = [stoneMat]
            let st = SCNNode(geometry: sp)
            st.position = v3(0.85 + cos(ang) * 1.60, 0.06, 0.85 + sin(ang) * 1.36)
            st.scale = v3(1.1, 0.52, 1.1)
            root.addChildNode(st)
        }

        let koiColors = [
            UIColor(red: 1.0, green: 0.35, blue: 0.14, alpha: 1.0),
            UIColor.white,
            UIColor(red: 1.0, green: 0.61, blue: 0.15, alpha: 1.0)
        ]
        for (idx, col) in koiColors.enumerated() {
            let koi = SCNNode(geometry: SCNCapsule(capRadius: 0.04, height: 0.20))
            koi.geometry?.materials = [pbrMaterial(color: col, roughness: 0.35, emission: col, emissionIntensity: 0.15)]
            koi.eulerAngles.x = Float.pi / 2
            root.addChildNode(koi)
            koiList.append((koi, 0.55 + Double(idx) * 0.26, 0.65 + Double(idx) * 0.18, Double(idx) * 2.1))
        }
    }

    private func buildPavilion() {
        let pav = SCNNode()
        pav.position = v3(-1.15, 0, -1.05)

        let deck = SCNNode(geometry: SCNBox(width: 1.78, height: 0.16, length: 1.68, chamferRadius: 0.02))
        deck.geometry?.materials = [pbrMaterial(color: UIColor(red: 0.36, green: 0.25, blue: 0.18, alpha: 1.0), roughness: 0.8)]
        deck.position = v3(0, 0.08, 0)
        pav.addChildNode(deck)

        let shojiMat = pbrMaterial(
            color: UIColor(red: 1.0, green: 0.94, blue: 0.80, alpha: 1.0),
            roughness: 0.35,
            emission: UIColor(red: 1.0, green: 0.72, blue: 0.36, alpha: 1.0),
            emissionIntensity: 1.4
        )
        emissives.append(EmissiveBinding(material: shojiMat, minIntensity: 0.25, maxIntensity: 1.65))
        let core = SCNNode(geometry: SCNBox(width: 1.30, height: 0.88, length: 1.24, chamferRadius: 0.02))
        core.geometry?.materials = [shojiMat]
        core.position = v3(0, 0.60, 0)
        pav.addChildNode(core)

        let pillarMat = pbrMaterial(color: UIColor(red: 0.23, green: 0.15, blue: 0.10, alpha: 1.0), roughness: 0.85)
        for x in [-0.66, 0.66] {
            for z in [-0.63, 0.63] {
                let p = SCNNode(geometry: SCNBox(width: 0.09, height: 0.92, length: 0.09, chamferRadius: 0.01))
                p.geometry?.materials = [pillarMat]
                p.position = v3(x, 0.60, z)
                pav.addChildNode(p)
            }
        }

        let tileMat = pbrMaterial(color: UIColor(red: 0.17, green: 0.20, blue: 0.27, alpha: 1.0), roughness: 0.65)
        let r1 = SCNNode(geometry: SCNPyramid(width: 1.98, height: 0.45, length: 1.92))
        r1.geometry?.materials = [tileMat]
        r1.position = v3(0, 1.04, 0)
        r1.castsShadow = true
        pav.addChildNode(r1)

        let r2 = SCNNode(geometry: SCNPyramid(width: 1.32, height: 0.42, length: 1.28))
        r2.geometry?.materials = [tileMat]
        r2.position = v3(0, 1.40, 0)
        r2.castsShadow = true
        pav.addChildNode(r2)

        let halo = makeGlowBillboard(color: UIColor(red: 1.0, green: 0.75, blue: 0.40, alpha: 1.0), size: 1.55)
        halo.position = v3(0, 0.65, 0.72)
        pav.addChildNode(halo)
        glowNodes.append(halo)

        let light = SCNLight()
        light.type = .omni
        light.color = UIColor(red: 1.0, green: 0.73, blue: 0.37, alpha: 1.0)
        light.intensity = 180
        light.attenuationStartDistance = 0.5
        light.attenuationEndDistance = 4.6
        let lNode = SCNNode()
        lNode.light = light
        lNode.position = v3(0.2, 0.7, 0.85)
        pav.addChildNode(lNode)
        pointLights.append(LightBinding(light: light, maxIntensity: 200))

        root.addChildNode(pav)
    }

    private func buildToriiAndLantern() {
        let torii = SCNNode()
        torii.position = v3(-1.35, 0, 1.45)
        torii.eulerAngles.y = 0.42
        let vermMat = pbrMaterial(color: UIColor(red: 0.85, green: 0.22, blue: 0.16, alpha: 1.0), roughness: 0.55)

        for x in [-0.46, 0.46] {
            let col = SCNNode(geometry: SCNCylinder(radius: 0.068, height: 1.18))
            col.geometry?.materials = [vermMat]
            col.position = v3(x, 0.59, 0)
            col.castsShadow = true
            torii.addChildNode(col)
        }
        let topBar = SCNNode(geometry: SCNBox(width: 1.36, height: 0.11, length: 0.13, chamferRadius: 0.02))
        topBar.geometry?.materials = [vermMat]
        topBar.position = v3(0, 1.18, 0)
        torii.addChildNode(topBar)

        let cap = SCNNode(geometry: SCNBox(width: 1.44, height: 0.06, length: 0.15, chamferRadius: 0.01))
        cap.geometry?.materials = [pbrMaterial(color: UIColor(red: 0.11, green: 0.11, blue: 0.15, alpha: 1.0), roughness: 0.7)]
        cap.position = v3(0, 1.26, 0)
        torii.addChildNode(cap)

        let subBar = SCNNode(geometry: SCNBox(width: 1.12, height: 0.075, length: 0.09, chamferRadius: 0.01))
        subBar.geometry?.materials = [vermMat]
        subBar.position = v3(0, 0.94, 0)
        torii.addChildNode(subBar)
        root.addChildNode(torii)

        // Stone Lantern (Toro)
        let stoneMat = pbrMaterial(color: UIColor(red: 0.50, green: 0.52, blue: 0.56, alpha: 1.0), roughness: 0.9)
        let toro = SCNNode()
        toro.position = v3(-0.55, 0, 0.52)
        let tBase = SCNNode(geometry: SCNCylinder(radius: 0.13, height: 0.45))
        tBase.geometry?.materials = [stoneMat]
        tBase.position = v3(0, 0.225, 0)
        toro.addChildNode(tBase)

        let tGlowMat = pbrMaterial(
            color: UIColor(red: 1.0, green: 0.95, blue: 0.77, alpha: 1.0),
            roughness: 0.25,
            emission: UIColor(red: 1.0, green: 0.74, blue: 0.35, alpha: 1.0),
            emissionIntensity: 1.8
        )
        emissives.append(EmissiveBinding(material: tGlowMat, minIntensity: 0.2, maxIntensity: 2.0))
        let chamber = SCNNode(geometry: SCNBox(width: 0.16, height: 0.16, length: 0.16, chamferRadius: 0.01))
        chamber.geometry?.materials = [tGlowMat]
        chamber.position = v3(0, 0.53, 0)
        toro.addChildNode(chamber)

        let hat = SCNNode(geometry: SCNCone(topRadius: 0.0, bottomRadius: 0.24, height: 0.16))
        hat.geometry?.materials = [stoneMat]
        hat.position = v3(0, 0.68, 0)
        toro.addChildNode(hat)

        let halo = makeGlowBillboard(color: UIColor(red: 1.0, green: 0.74, blue: 0.35, alpha: 1.0), size: 0.95)
        halo.position = v3(0, 0.55, 0)
        toro.addChildNode(halo)
        glowNodes.append(halo)
        root.addChildNode(toro)
    }

    private func buildSakuraTreesAndParticles() {
        func addTree(x: Double, z: Double, scale: Double) {
            let tg = SCNNode()
            tg.position = v3(x, 0, z)
            let barkMat = pbrMaterial(color: UIColor(red: 0.30, green: 0.21, blue: 0.17, alpha: 1.0), roughness: 0.9)
            let trunk = SCNNode(geometry: SCNCylinder(radius: CGFloat(0.10 * scale), height: CGFloat(0.95 * scale)))
            trunk.geometry?.materials = [barkMat]
            trunk.position = v3(0, 0.46 * scale, 0)
            trunk.eulerAngles.z = 0.12
            trunk.castsShadow = true
            tg.addChildNode(trunk)

            let p1 = pbrMaterial(color: UIColor(red: 1.0, green: 0.62, blue: 0.77, alpha: 1.0), roughness: 0.75)
            let p2 = pbrMaterial(color: UIColor(red: 1.0, green: 0.76, blue: 0.86, alpha: 1.0), roughness: 0.72)
            let canopies: [(Double, Double, Double, Double, SCNMaterial)] = [
                (0.12, 1.15, 0, 0.56, p1), (-0.28, 1.02, 0.22, 0.44, p2),
                (0.42, 0.96, -0.18, 0.42, p2), (0.05, 1.38, -0.10, 0.38, p1)
            ]
            for (bx, by, bz, r, m) in canopies {
                let sp = SCNSphere(radius: CGFloat(r * scale))
                sp.segmentCount = 10
                sp.materials = [m]
                let b = SCNNode(geometry: sp)
                b.position = v3(bx * scale, by * scale, bz * scale)
                b.castsShadow = true
                tg.addChildNode(b)
            }
            root.addChildNode(tg)
            sakuraTrees.append(tg)
        }
        addTree(x: 1.45, z: -1.35, scale: 1.15)
        addTree(x: -2.0, z: 0.20, scale: 0.85)

        // Drifting Sakura Petals
        let petalMat = SCNMaterial()
        petalMat.lightingModel = .constant
        petalMat.diffuse.contents = UIColor(red: 1.0, green: 0.72, blue: 0.83, alpha: 1.0)
        petalMat.isDoubleSided = true
        for i in 0..<32 {
            let p = SCNNode(geometry: SCNPlane(width: 0.08, height: 0.048))
            p.geometry?.materials = [petalMat]
            root.addChildNode(p)
            petals.append((
                p,
                Double((i * 37) % 100) / 100.0 * 4.6 - 2.3,
                0.3 + Double((i * 53) % 100) / 100.0 * 2.5,
                Double((i * 71) % 100) / 100.0 * 4.6 - 2.3,
                0.28 + Double(i % 5) * 0.05,
                Double(i) * 0.7
            ))
        }

        // Fireflies at night
        for i in 0..<10 {
            let ff = makeGlowBillboard(color: UIColor(red: 0.91, green: 1.0, blue: 0.47, alpha: 1.0), size: 0.26)
            root.addChildNode(ff)
            fireflies.append((ff, Double(i) * 0.9, 0.45 + Double(i % 4) * 0.25, 0.35 + Double(i % 3) * 0.22))
        }
    }

    func update(dt: Double, elapsed: Double, env: AtmosphereState) {
        if petalBurst > 0 { petalBurst = max(0, petalBurst - dt * 0.8) }

        for k in koiList {
            let a = elapsed * k.speed + k.offset
            let nx = 0.85 + cos(a) * k.radius
            let nz = 0.85 + sin(a * 1.2) * k.radius * 0.78
            let dx = nx - Double(k.node.position.x)
            let dz = nz - Double(k.node.position.z)
            k.node.position = v3(nx, 0.06, nz)
            k.node.eulerAngles.z = Float(-atan2(dz, dx) + Double.pi / 2.0)
        }

        for (idx, tr) in sakuraTrees.enumerated() {
            tr.eulerAngles.z = Float(sin(elapsed * 1.4 + Double(idx)) * (0.02 + env.windStrength * 0.07))
        }

        let driftMult = 1.0 + petalBurst * 2.4 + env.windStrength * 1.5
        for idx in petals.indices {
            petals[idx].y -= dt * petals[idx].speed * (0.8 + petalBurst * 0.9)
            petals[idx].x += dt * (0.28 * driftMult) + sin(elapsed * 2.0 + petals[idx].phase) * dt * 0.22
            petals[idx].z += cos(elapsed * 1.7 + petals[idx].phase) * dt * 0.18
            if petals[idx].y < 0.08 || petals[idx].x > 2.7 {
                petals[idx].y = 2.4 + Double(idx % 5) * 0.16
                petals[idx].x = -2.3 + Double((idx * 17) % 100) / 100.0 * 3.8
                petals[idx].z = Double((idx * 29) % 100) / 100.0 * 4.2 - 2.1
            }
            let n = petals[idx].node
            n.position = v3(petals[idx].x, petals[idx].y, petals[idx].z)
            n.eulerAngles = SCNVector3(Float(elapsed * 2.2 + petals[idx].phase), Float(elapsed * 1.6), Float(petals[idx].phase))
        }

        for f in fireflies {
            let pulse = 0.5 + 0.5 * sin(elapsed * 3.5 + f.phase)
            f.node.position = v3(
                0.85 + cos(elapsed * 0.55 + f.phase) * f.radius,
                f.yBase + sin(elapsed * 1.8 + f.phase) * 0.16,
                0.85 + sin(elapsed * 0.70 + f.phase) * f.radius * 0.85
            )
            f.node.opacity = CGFloat(env.nightFactor * (0.25 + pulse * 0.75))
        }

        for item in emissives {
            let v = item.minIntensity + (item.maxIntensity - item.minIntensity) * env.nightFactor
            item.material.emission.intensity = CGFloat(v * 0.72)
        }
        for halo in glowNodes {
            halo.opacity = CGFloat(0.08 + env.nightFactor * 0.30)
        }
        for pl in pointLights {
            pl.light.intensity = CGFloat(pl.maxIntensity * env.nightFactor)
        }
    }

    func triggerEasterEgg() -> String {
        petalBurst = 1.0
        return L10n.string("Sakura breeze! Cherry blossoms swirling")
    }
}

// MARK: - World 5: London (Big Ben, Red Bus & Thames)

final class LondonDioramaWorld: DioramaWorld {
    let worldID: DioramaWorldID = .london
    let root = SCNNode()

    private let roadMat = SCNMaterial()
    private var emissives: [EmissiveBinding] = []
    private var glowNodes: [SCNNode] = []
    private var pointLights: [LightBinding] = []
    private let busNode = SCNNode()
    private let umbrellaNode = SCNNode()
    private var chimePulse: Double = 0.0

    init() {
        roadMat.lightingModel = .physicallyBased
        roadMat.diffuse.contents = ProceduralTextures.londonCobbleRoadTexture()
        roadMat.roughness.contents = CGFloat(0.50)
        roadMat.metalness.contents = CGFloat(0.14)

        let slab = makeDioramaSlab(
            topMat: roadMat,
            sideColor: UIColor(red: 0.16, green: 0.18, blue: 0.24, alpha: 1.0),
            bottomColor: UIColor(red: 0.09, green: 0.10, blue: 0.15, alpha: 1.0)
        )
        root.addChildNode(slab)

        buildBigBen()
        buildTownhouse()
        buildDoubleDeckerBus()
        buildPhoneBoxAndLamps()
    }

    private func buildBigBen() {
        let tower = SCNNode()
        tower.position = v3(-1.45, 0, -1.25)

        let stoneMat = pbrMaterial(color: UIColor(red: 0.72, green: 0.63, blue: 0.48, alpha: 1.0), roughness: 0.82)
        let trimMat = pbrMaterial(color: UIColor(red: 0.54, green: 0.46, blue: 0.35, alpha: 1.0), roughness: 0.85)
        let roofMat = pbrMaterial(color: UIColor(red: 0.17, green: 0.22, blue: 0.27, alpha: 1.0), roughness: 0.65)

        // Base Gothic shaft
        let shaft = SCNNode(geometry: SCNBox(width: 0.92, height: 2.10, length: 0.92, chamferRadius: 0.02))
        shaft.geometry?.materials = [stoneMat]
        shaft.position = v3(0, 1.05, 0)
        shaft.castsShadow = true
        tower.addChildNode(shaft)

        // Clock belfry chamber with 4 glowing golden clock dials!
        let clockImg = ProceduralTextures.londonClockFaceTexture()
        let clockMat = SCNMaterial()
        clockMat.lightingModel = .physicallyBased
        clockMat.diffuse.contents = clockImg
        clockMat.emission.contents = clockImg
        clockMat.emission.intensity = 1.45
        emissives.append(EmissiveBinding(material: clockMat, minIntensity: 0.45, maxIntensity: 1.85))

        let belfryGeo = SCNBox(width: 1.04, height: 0.72, length: 1.04, chamferRadius: 0.02)
        belfryGeo.materials = [clockMat, clockMat, clockMat, clockMat, trimMat, trimMat]
        let belfry = SCNNode(geometry: belfryGeo)
        belfry.position = v3(0, 2.46, 0)
        belfry.castsShadow = true
        tower.addChildNode(belfry)

        // Steep Victorian spire roof
        let spire1 = SCNNode(geometry: SCNPyramid(width: 1.08, height: 0.68, length: 1.08))
        spire1.geometry?.materials = [roofMat]
        spire1.position = v3(0, 2.82, 0)
        tower.addChildNode(spire1)

        let pinnacle = SCNNode(geometry: SCNCone(topRadius: 0.01, bottomRadius: 0.18, height: 0.52))
        pinnacle.geometry?.materials = [pbrMaterial(color: UIColor(red: 0.82, green: 0.67, blue: 0.30, alpha: 1.0), roughness: 0.4, metalness: 0.5)]
        pinnacle.position = v3(0, 3.60, 0)
        tower.addChildNode(pinnacle)

        let clockGlow = makeGlowBillboard(color: UIColor(red: 1.0, green: 0.86, blue: 0.48, alpha: 1.0), size: 1.55)
        clockGlow.position = v3(0.42, 2.46, 0.42)
        tower.addChildNode(clockGlow)
        glowNodes.append(clockGlow)

        let clockLight = SCNLight()
        clockLight.type = .omni
        clockLight.color = UIColor(red: 1.0, green: 0.84, blue: 0.44, alpha: 1.0)
        clockLight.intensity = 190
        clockLight.attenuationEndDistance = 5.2
        let lNode = SCNNode()
        lNode.light = clockLight
        lNode.position = v3(0.6, 2.5, 0.6)
        tower.addChildNode(lNode)
        pointLights.append(LightBinding(light: clockLight, maxIntensity: 210))

        root.addChildNode(tower)
    }

    private func buildTownhouse() {
        let th = SCNNode()
        th.position = v3(0.95, 0, -1.35)

        let brickMat = pbrMaterial(color: UIColor(red: 0.54, green: 0.25, blue: 0.22, alpha: 1.0), roughness: 0.84)
        let winImg = ProceduralTextures.windowGridTexture(
            cols: 4, rows: 3,
            baseColor: UIColor(red: 0.50, green: 0.24, blue: 0.21, alpha: 1.0),
            litColors: [UIColor(red: 1.0, green: 0.85, blue: 0.54, alpha: 1.0), UIColor(red: 1.0, green: 0.78, blue: 0.42, alpha: 1.0)],
            litChance: 0.72, seed: 42
        )
        let frontMat = SCNMaterial()
        frontMat.lightingModel = .physicallyBased
        frontMat.diffuse.contents = winImg
        frontMat.emission.contents = winImg
        frontMat.emission.intensity = 0.9
        emissives.append(EmissiveBinding(material: frontMat, minIntensity: 0.12, maxIntensity: 1.15))

        let bodyGeo = SCNBox(width: 2.15, height: 1.38, length: 1.25, chamferRadius: 0.02)
        bodyGeo.materials = [frontMat, brickMat, brickMat, brickMat, brickMat, brickMat]
        let body = SCNNode(geometry: bodyGeo)
        body.position = v3(0, 0.69, 0)
        body.castsShadow = true
        th.addChildNode(body)

        let roof = SCNNode(geometry: SCNBox(width: 2.22, height: 0.14, length: 1.32, chamferRadius: 0.02))
        roof.geometry?.materials = [pbrMaterial(color: UIColor(red: 0.19, green: 0.21, blue: 0.26, alpha: 1.0), roughness: 0.7)]
        roof.position = v3(0, 1.44, 0)
        th.addChildNode(roof)
        root.addChildNode(th)
    }

    private func buildDoubleDeckerBus() {
        busNode.position = v3(0.25, 0.0, 0.55)
        let redMat = pbrMaterial(color: UIColor(red: 0.85, green: 0.14, blue: 0.16, alpha: 1.0), roughness: 0.35, metalness: 0.15)
        let winMat = pbrMaterial(
            color: UIColor(red: 1.0, green: 0.92, blue: 0.70, alpha: 1.0),
            roughness: 0.2,
            emission: UIColor(red: 1.0, green: 0.78, blue: 0.36, alpha: 1.0),
            emissionIntensity: 1.2
        )
        emissives.append(EmissiveBinding(material: winMat, minIntensity: 0.2, maxIntensity: 1.5))

        let body = SCNNode(geometry: SCNBox(width: 1.18, height: 0.62, length: 0.44, chamferRadius: 0.05))
        body.geometry?.materials = [redMat]
        body.position = v3(0, 0.39, 0)
        body.castsShadow = true
        busNode.addChildNode(body)

        for yRow in [0.28, 0.52] {
            let strip = SCNNode(geometry: SCNBox(width: 1.02, height: 0.14, length: 0.46, chamferRadius: 0.01))
            strip.geometry?.materials = [winMat]
            strip.position = v3(0, yRow, 0)
            busNode.addChildNode(strip)
        }

        let wheelMat = pbrMaterial(color: UIColor(red: 0.10, green: 0.10, blue: 0.12, alpha: 1.0), roughness: 0.9)
        for wx in [-0.36, 0.36] {
            for wz in [-0.21, 0.21] {
                let w = SCNNode(geometry: SCNCylinder(radius: 0.10, height: 0.06))
                w.geometry?.materials = [wheelMat]
                w.eulerAngles.x = Float.pi / 2
                w.position = v3(wx, 0.10, wz)
                busNode.addChildNode(w)
            }
        }

        let headlight = makeGlowBillboard(color: UIColor(red: 1.0, green: 0.94, blue: 0.72, alpha: 1.0), size: 0.55)
        headlight.position = v3(0.64, 0.20, 0)
        busNode.addChildNode(headlight)
        glowNodes.append(headlight)

        root.addChildNode(busNode)
    }

    private func buildPhoneBoxAndLamps() {
        // Iconic Red K6 Telephone Box
        let phone = SCNNode()
        phone.position = v3(-1.45, 0, 0.05)
        let redMat = pbrMaterial(color: UIColor(red: 0.84, green: 0.14, blue: 0.16, alpha: 1.0), roughness: 0.42)
        let box = SCNNode(geometry: SCNBox(width: 0.24, height: 0.52, length: 0.24, chamferRadius: 0.02))
        box.geometry?.materials = [redMat]
        box.position = v3(0, 0.26, 0)
        phone.addChildNode(box)
        let glowPane = SCNNode(geometry: SCNBox(width: 0.16, height: 0.32, length: 0.25, chamferRadius: 0.01))
        let gMat = pbrMaterial(color: UIColor(red: 1.0, green: 0.92, blue: 0.72, alpha: 1.0), emission: UIColor(red: 1.0, green: 0.78, blue: 0.36, alpha: 1.0), emissionIntensity: 1.2)
        emissives.append(EmissiveBinding(material: gMat, minIntensity: 0.2, maxIntensity: 1.5))
        glowPane.geometry?.materials = [gMat]
        glowPane.position = v3(0, 0.28, 0)
        phone.addChildNode(glowPane)
        root.addChildNode(phone)

        // Victorian Thames Embankment Lamps
        let ironMat = pbrMaterial(color: UIColor(red: 0.11, green: 0.13, blue: 0.16, alpha: 1.0), roughness: 0.45, metalness: 0.6)
        for lx in [-1.85, 0.0, 1.85] {
            let pole = SCNNode(geometry: SCNCylinder(radius: 0.028, height: 0.92))
            pole.geometry?.materials = [ironMat]
            pole.position = v3(lx, 0.46, 1.48)
            root.addChildNode(pole)

            let globe = SCNNode(geometry: SCNSphere(radius: 0.075))
            let bMat = pbrMaterial(color: UIColor(red: 1.0, green: 0.95, blue: 0.78, alpha: 1.0), emission: UIColor(red: 1.0, green: 0.80, blue: 0.42, alpha: 1.0), emissionIntensity: 1.7)
            emissives.append(EmissiveBinding(material: bMat, minIntensity: 0.12, maxIntensity: 2.0))
            globe.geometry?.materials = [bMat]
            globe.position = v3(lx, 0.94, 1.48)
            root.addChildNode(globe)

            let halo = makeGlowBillboard(color: UIColor(red: 1.0, green: 0.82, blue: 0.45, alpha: 1.0), size: 0.92)
            halo.position = v3(lx, 0.94, 1.48)
            root.addChildNode(halo)
            glowNodes.append(halo)
        }

        // Pedestrian with classic black London umbrella
        let ped = SCNNode()
        ped.position = v3(-0.75, 0, 1.32)
        let coat = SCNNode(geometry: SCNCapsule(capRadius: 0.06, height: 0.26))
        coat.geometry?.materials = [pbrMaterial(color: UIColor(red: 0.65, green: 0.56, blue: 0.44, alpha: 1.0), roughness: 0.8)]
        coat.position = v3(0, 0.14, 0)
        ped.addChildNode(coat)
        let umb = SCNNode(geometry: SCNCone(topRadius: 0.0, bottomRadius: 0.20, height: 0.10))
        umb.geometry?.materials = [pbrMaterial(color: UIColor(red: 0.10, green: 0.11, blue: 0.14, alpha: 1.0), roughness: 0.4)]
        umb.position = v3(0, 0.42, 0)
        ped.addChildNode(umb)
        umbrellaNode.addChildNode(umb)
        ped.addChildNode(umbrellaNode)
        root.addChildNode(ped)
    }

    func update(dt: Double, elapsed: Double, env: AtmosphereState) {
        let isWet = env.weather == .rain || env.weather == .gale
        roadMat.roughness.contents = CGFloat(isWet ? 0.34 : 0.64)
        roadMat.metalness.contents = CGFloat(isWet ? 0.16 : 0.08)

        if chimePulse > 0 { chimePulse = max(0, chimePulse - dt * 1.4) }
        let boost = 1.0 + chimePulse * 0.85

        for item in emissives {
            let v = item.minIntensity + (item.maxIntensity - item.minIntensity) * env.nightFactor
            item.material.emission.intensity = CGFloat(v * 0.72 * boost)
        }
        for halo in glowNodes {
            halo.opacity = CGFloat(min(0.42, (0.08 + env.nightFactor * 0.32) * boost))
        }
        for pl in pointLights {
            pl.light.intensity = CGFloat(pl.maxIntensity * max(0.35, env.nightFactor) * boost)
        }

        // Bus gently glides along Westminster avenue
        busNode.position.x = Float(sin(elapsed * 0.35) * 1.35)
        busNode.position.y = Float(abs(sin(elapsed * 6.0)) * 0.008)

        let showUmb: Float = env.weather != .clear ? 1.0 : 0.01
        let cur = umbrellaNode.scale.x
        let next = cur + (showUmb - cur) * Float(min(1.0, dt * 6.0))
        umbrellaNode.scale = SCNVector3(next, next, next)
    }

    func triggerEasterEgg() -> String {
        chimePulse = 1.0
        return L10n.string("Big Ben chimes! Westminster glowing")
    }
}

// MARK: - World 6: Arabia (Riyadh / Dubai Golden Desert & Skybridge Oasis)

final class ArabiaDioramaWorld: DioramaWorld {
    let worldID: DioramaWorldID = .arabia
    let root = SCNNode()

    private var emissives: [EmissiveBinding] = []
    private var glowNodes: [SCNNode] = []
    private var pointLights: [LightBinding] = []
    private var palms: [SCNNode] = []
    private var oasisPool = SCNNode()
    private var shimmerPulse: Double = 0.0

    init() {
        let sandMat = SCNMaterial()
        sandMat.lightingModel = .physicallyBased
        sandMat.diffuse.contents = ProceduralTextures.arabiaSandTexture()
        sandMat.roughness.contents = CGFloat(0.84)
        sandMat.metalness.contents = CGFloat(0.03)

        let slab = makeDioramaSlab(
            topMat: sandMat,
            sideColor: UIColor(red: 0.56, green: 0.39, blue: 0.24, alpha: 1.0),
            bottomColor: UIColor(red: 0.33, green: 0.22, blue: 0.14, alpha: 1.0)
        )
        root.addChildNode(slab)

        buildDunes()
        buildKingdomSkybridgeTower()
        buildArabianPavilion()
        buildOasisAndPalms()
    }

    private func buildDunes() {
        let duneMat = pbrMaterial(color: UIColor(red: 0.88, green: 0.69, blue: 0.42, alpha: 1.0), roughness: 0.86)
        let configs: [(Double, Double, Double, Double, Double, Double)] = [
            (-1.6, 0.14, -1.65, 1.45, 0.42, 1.35),
            (1.65, 0.10, -1.55, 1.30, 0.34, 1.20),
            (-1.85, 0.08, 1.75, 1.10, 0.26, 0.95)
        ]
        for (x, y, z, sx, sy, sz) in configs {
            let sp = SCNSphere(radius: 0.85)
            sp.segmentCount = 12
            sp.materials = [duneMat]
            let d = SCNNode(geometry: sp)
            d.position = v3(x, y, z)
            d.scale = v3(sx, sy, sz)
            root.addChildNode(d)
        }
    }

    private func buildKingdomSkybridgeTower() {
        // Futuristic Riyadh Kingdom-Centre-inspired parabolic skybridge spire
        let tower = SCNNode()
        tower.position = v3(-0.95, 0, -1.15)
        tower.eulerAngles.y = 0.35

        let glassImg = ProceduralTextures.windowGridTexture(
            cols: 4, rows: 7,
            baseColor: UIColor(red: 0.16, green: 0.25, blue: 0.38, alpha: 1.0),
            litColors: [
                UIColor(red: 1.0, green: 0.88, blue: 0.56, alpha: 1.0),
                UIColor(red: 0.45, green: 0.92, blue: 1.0, alpha: 1.0),
                UIColor(red: 1.0, green: 0.96, blue: 0.86, alpha: 1.0)
            ],
            litChance: 0.65, seed: 77
        )
        let glassMat = SCNMaterial()
        glassMat.lightingModel = .physicallyBased
        glassMat.diffuse.contents = glassImg
        glassMat.emission.contents = glassImg
        glassMat.emission.intensity = 0.8
        glassMat.roughness.contents = CGFloat(0.22)
        glassMat.metalness.contents = CGFloat(0.55)
        emissives.append(EmissiveBinding(material: glassMat, minIntensity: 0.15, maxIntensity: 1.15))

        // Main lower fuselage
        let lower = SCNNode(geometry: SCNBox(width: 1.05, height: 1.75, length: 0.52, chamferRadius: 0.08))
        lower.geometry?.materials = [glassMat]
        lower.position = v3(0, 0.875, 0)
        lower.castsShadow = true
        tower.addChildNode(lower)

        // Twin upper horns forming the iconic Riyadh skybridge silhouette
        for side in [-1.0, 1.0] {
            let horn = SCNNode(geometry: SCNBox(width: 0.28, height: 1.18, length: 0.44, chamferRadius: 0.05))
            horn.geometry?.materials = [glassMat]
            horn.position = v3(side * 0.34, 2.28, 0)
            horn.eulerAngles.z = Float(-side * 0.08)
            horn.castsShadow = true
            tower.addChildNode(horn)
        }

        // Glowing golden-cyan skybridge arch across the top!
        let bridgeMat = pbrMaterial(
            color: UIColor(red: 0.95, green: 0.96, blue: 1.0, alpha: 1.0),
            roughness: 0.2,
            metalness: 0.5,
            emission: UIColor(red: 0.36, green: 0.92, blue: 0.96, alpha: 1.0),
            emissionIntensity: 1.65
        )
        emissives.append(EmissiveBinding(material: bridgeMat, minIntensity: 0.4, maxIntensity: 2.1))
        let skybridge = SCNNode(geometry: SCNBox(width: 0.72, height: 0.14, length: 0.30, chamferRadius: 0.04))
        skybridge.geometry?.materials = [bridgeMat]
        skybridge.position = v3(0, 2.72, 0)
        tower.addChildNode(skybridge)

        let spireHalo = makeGlowBillboard(color: UIColor(red: 0.38, green: 0.92, blue: 0.98, alpha: 1.0), size: 1.5)
        spireHalo.position = v3(0, 2.72, 0)
        tower.addChildNode(spireHalo)
        glowNodes.append(spireHalo)

        let spireLight = SCNLight()
        spireLight.type = .omni
        spireLight.color = UIColor(red: 0.45, green: 0.92, blue: 0.98, alpha: 1.0)
        spireLight.intensity = 175
        spireLight.attenuationEndDistance = 5.2
        let lNode = SCNNode()
        lNode.light = spireLight
        lNode.position = v3(0, 2.75, 0.4)
        tower.addChildNode(lNode)
        pointLights.append(LightBinding(light: spireLight, maxIntensity: 205))

        root.addChildNode(tower)
    }

    private func buildArabianPavilion() {
        let pav = SCNNode()
        pav.position = v3(-1.15, 0, 0.95)

        let sandstone = pbrMaterial(color: UIColor(red: 0.87, green: 0.76, blue: 0.58, alpha: 1.0), roughness: 0.82)
        let goldAccent = pbrMaterial(color: UIColor(red: 0.86, green: 0.68, blue: 0.32, alpha: 1.0), roughness: 0.38, metalness: 0.55)

        let base = SCNNode(geometry: SCNBox(width: 1.32, height: 0.78, length: 1.18, chamferRadius: 0.03))
        base.geometry?.materials = [sandstone]
        base.position = v3(0, 0.39, 0)
        base.castsShadow = true
        pav.addChildNode(base)

        // Traditional central sandstone dome with golden finial
        let dome = SCNNode(geometry: SCNSphere(radius: 0.46))
        dome.geometry?.materials = [sandstone]
        dome.position = v3(0, 0.82, 0)
        pav.addChildNode(dome)

        let finial = SCNNode(geometry: SCNCone(topRadius: 0.01, bottomRadius: 0.07, height: 0.24))
        finial.geometry?.materials = [goldAccent]
        finial.position = v3(0, 1.36, 0)
        pav.addChildNode(finial)

        // Glowing warm Mashrabiya arched windows & brass Fanoos lanterns
        let lanternGlowMat = pbrMaterial(
            color: UIColor(red: 1.0, green: 0.90, blue: 0.62, alpha: 1.0),
            roughness: 0.25,
            emission: UIColor(red: 1.0, green: 0.68, blue: 0.22, alpha: 1.0),
            emissionIntensity: 1.65
        )
        emissives.append(EmissiveBinding(material: lanternGlowMat, minIntensity: 0.35, maxIntensity: 2.0))

        let arch = SCNNode(geometry: SCNCapsule(capRadius: 0.16, height: 0.52))
        arch.geometry?.materials = [lanternGlowMat]
        arch.position = v3(0.65, 0.28, 0)
        pav.addChildNode(arch)

        let fanoosHalo = makeGlowBillboard(color: UIColor(red: 1.0, green: 0.72, blue: 0.26, alpha: 1.0), size: 1.45)
        fanoosHalo.position = v3(0.74, 0.36, 0)
        pav.addChildNode(fanoosHalo)
        glowNodes.append(fanoosHalo)

        let warmLight = SCNLight()
        warmLight.type = .omni
        warmLight.color = UIColor(red: 1.0, green: 0.70, blue: 0.26, alpha: 1.0)
        warmLight.intensity = 185
        warmLight.attenuationEndDistance = 4.5
        let lNode = SCNNode()
        lNode.light = warmLight
        lNode.position = v3(0.95, 0.55, 0.2)
        pav.addChildNode(lNode)
        pointLights.append(LightBinding(light: warmLight, maxIntensity: 210))

        root.addChildNode(pav)
    }

    private func buildOasisAndPalms() {
        // Turquoise Desert Oasis Pool with Sandstone Rim
        let poolRim = SCNNode(geometry: SCNTorus(ringRadius: 1.18, pipeRadius: 0.085))
        poolRim.geometry?.materials = [pbrMaterial(color: UIColor(red: 0.84, green: 0.72, blue: 0.54, alpha: 1.0), roughness: 0.85)]
        poolRim.position = v3(1.15, 0.05, 0.95)
        poolRim.scale = v3(1.12, 0.65, 0.85)
        root.addChildNode(poolRim)

        let poolGeo = SCNCylinder(radius: 1.15, height: 0.06)
        poolGeo.radialSegmentCount = 24
        poolGeo.materials = [pbrMaterial(color: UIColor(red: 0.14, green: 0.72, blue: 0.76, alpha: 0.94), roughness: 0.22, metalness: 0.18)]
        oasisPool = SCNNode(geometry: poolGeo)
        oasisPool.position = v3(1.15, 0.03, 0.95)
        oasisPool.scale = v3(1.12, 1.0, 0.85)
        root.addChildNode(oasisPool)

        // Sculpted Date Palm Trees with Graceful Arched Two-Segment Fronds!
        let trunkMat = pbrMaterial(color: UIColor(red: 0.48, green: 0.33, blue: 0.20, alpha: 1.0), roughness: 0.9)
        let frondMat = pbrMaterial(color: UIColor(red: 0.24, green: 0.58, blue: 0.32, alpha: 1.0), roughness: 0.76)
        let dateMat = pbrMaterial(color: UIColor(red: 0.84, green: 0.56, blue: 0.18, alpha: 1.0), roughness: 0.65)

        let palmSpecs: [(Double, Double, Double, Float)] = [
            (1.65, -0.35, 1.05, 0.16),
            (0.45, 1.85, 0.86, -0.14),
            (1.95, 1.65, 0.90, 0.12)
        ]
        for (px, pz, sc, lean) in palmSpecs {
            let pg = SCNNode()
            pg.position = v3(px, 0, pz)
            let trunk = SCNNode(geometry: SCNCone(topRadius: CGFloat(0.048 * sc), bottomRadius: CGFloat(0.082 * sc), height: CGFloat(1.15 * sc)))
            trunk.geometry?.materials = [trunkMat]
            trunk.position = v3(0, 0.56 * sc, 0)
            trunk.eulerAngles.z = lean
            trunk.castsShadow = true
            pg.addChildNode(trunk)

            let crown = SCNNode()
            crown.position = v3(Double(-sin(lean)) * 0.54 * sc, 1.12 * sc, 0)
            let dates = SCNNode(geometry: SCNSphere(radius: CGFloat(0.085 * sc)))
            dates.geometry?.materials = [dateMat]
            dates.position = v3(0, -0.06 * sc, 0)
            crown.addChildNode(dates)

            for i in 0..<7 {
                let ang = Double(i) * (.pi * 2.0 / 7.0)
                let branch = SCNNode()
                branch.eulerAngles.y = Float(-ang)
                // Inner rising leaf segment
                let seg1 = SCNNode(geometry: SCNCone(topRadius: CGFloat(0.06 * sc), bottomRadius: CGFloat(0.095 * sc), height: CGFloat(0.36 * sc)))
                seg1.geometry?.materials = [frondMat]
                seg1.scale = v3(1.0, 1.0, 0.25)
                seg1.eulerAngles.z = -1.15
                seg1.position = v3(0.16 * sc, 0.06 * sc, 0)
                branch.addChildNode(seg1)
                // Outer drooping leaf tip
                let seg2 = SCNNode(geometry: SCNCone(topRadius: 0.005, bottomRadius: CGFloat(0.075 * sc), height: CGFloat(0.42 * sc)))
                seg2.geometry?.materials = [frondMat]
                seg2.scale = v3(1.0, 1.0, 0.22)
                seg2.eulerAngles.z = -2.18
                seg2.position = v3(0.44 * sc, -0.02 * sc, 0)
                branch.addChildNode(seg2)
                crown.addChildNode(branch)
            }
            pg.addChildNode(crown)
            root.addChildNode(pg)
            palms.append(pg)
        }
    }

    func update(dt: Double, elapsed: Double, env: AtmosphereState) {
        if shimmerPulse > 0 { shimmerPulse = max(0, shimmerPulse - dt * 1.2) }
        let boost = 1.0 + shimmerPulse * 1.1

        for item in emissives {
            let v = item.minIntensity + (item.maxIntensity - item.minIntensity) * env.nightFactor
            item.material.emission.intensity = CGFloat(v * boost)
        }
        for halo in glowNodes {
            halo.opacity = CGFloat(min(0.40, (0.12 + env.nightFactor * 0.26) * boost))
        }
        for pl in pointLights {
            pl.light.intensity = CGFloat(pl.maxIntensity * max(0.32, env.nightFactor) * boost)
        }
        for (idx, palm) in palms.enumerated() {
            palm.eulerAngles.z = Float(sin(elapsed * 1.6 + Double(idx)) * (0.03 + env.windStrength * 0.11))
        }
    }

    func triggerEasterEgg() -> String {
        shimmerPulse = 1.0
        return L10n.string("Arabian light show! Skybridge & lanterns glowing")
    }
}

// MARK: - World 7: New York (Art Deco Midtown Spire & Yellow Cab)

final class NewYorkDioramaWorld: DioramaWorld {
    let worldID: DioramaWorldID = .newYork
    let root = SCNNode()

    private let roadMat = SCNMaterial()
    private var emissives: [EmissiveBinding] = []
    private var glowNodes: [SCNNode] = []
    private var pointLights: [LightBinding] = []
    private let taxiNode = SCNNode()
    private var steamPuffs: [(node: SCNNode, age: Double)] = []
    private var marqueePulse: Double = 0.0

    init() {
        roadMat.lightingModel = .physicallyBased
        roadMat.diffuse.contents = ProceduralTextures.nyAvenueRoadTexture()
        roadMat.roughness.contents = CGFloat(0.55)
        roadMat.metalness.contents = CGFloat(0.14)

        let slab = makeDioramaSlab(
            topMat: roadMat,
            sideColor: UIColor(red: 0.12, green: 0.13, blue: 0.18, alpha: 1.0),
            bottomColor: UIColor(red: 0.07, green: 0.08, blue: 0.12, alpha: 1.0)
        )
        root.addChildNode(slab)

        buildArtDecoSkyscraper()
        buildBrickWalkupWithWaterTower()
        buildYellowCabAndSteam()
    }

    private func buildArtDecoSkyscraper() {
        let tower = SCNNode()
        tower.position = v3(-1.15, 0, -1.15)

        let winImg = ProceduralTextures.windowGridTexture(
            cols: 5, rows: 7,
            baseColor: UIColor(red: 0.22, green: 0.24, blue: 0.31, alpha: 1.0),
            litColors: [
                UIColor(red: 1.0, green: 0.90, blue: 0.64, alpha: 1.0),
                UIColor(red: 0.88, green: 0.94, blue: 1.0, alpha: 1.0),
                UIColor(red: 1.0, green: 0.80, blue: 0.44, alpha: 1.0)
            ],
            litChance: 0.74, seed: 88
        )
        let mat = SCNMaterial()
        mat.lightingModel = .physicallyBased
        mat.diffuse.contents = winImg
        mat.emission.contents = winImg
        mat.emission.intensity = 0.85
        emissives.append(EmissiveBinding(material: mat, minIntensity: 0.12, maxIntensity: 1.1))

        // Stepped Art Deco Empire-style massing
        let tier1 = SCNNode(geometry: SCNBox(width: 1.48, height: 1.65, length: 1.42, chamferRadius: 0.02))
        tier1.geometry?.materials = [mat]
        tier1.position = v3(0, 0.825, 0)
        tier1.castsShadow = true
        tower.addChildNode(tier1)

        let tier2 = SCNNode(geometry: SCNBox(width: 1.04, height: 1.05, length: 1.00, chamferRadius: 0.02))
        tier2.geometry?.materials = [mat]
        tier2.position = v3(0, 2.15, 0)
        tier2.castsShadow = true
        tower.addChildNode(tier2)

        // Illuminated Art Deco Crown & Spire
        let crownMat = pbrMaterial(
            color: UIColor(red: 0.96, green: 0.94, blue: 0.88, alpha: 1.0),
            roughness: 0.3,
            metalness: 0.5,
            emission: UIColor(red: 1.0, green: 0.82, blue: 0.42, alpha: 1.0),
            emissionIntensity: 1.5
        )
        emissives.append(EmissiveBinding(material: crownMat, minIntensity: 0.3, maxIntensity: 1.9))
        let crown = SCNNode(geometry: SCNBox(width: 0.60, height: 0.38, length: 0.60, chamferRadius: 0.02))
        crown.geometry?.materials = [crownMat]
        crown.position = v3(0, 2.86, 0)
        tower.addChildNode(crown)

        let spire = SCNNode(geometry: SCNCylinder(radius: 0.04, height: 0.85))
        spire.geometry?.materials = [crownMat]
        spire.position = v3(0, 3.45, 0)
        tower.addChildNode(spire)

        let beacon = makeGlowBillboard(color: UIColor(red: 1.0, green: 0.84, blue: 0.42, alpha: 1.0), size: 1.35)
        beacon.position = v3(0, 2.95, 0)
        tower.addChildNode(beacon)
        glowNodes.append(beacon)

        let spireLight = SCNLight()
        spireLight.type = .omni
        spireLight.color = UIColor(red: 1.0, green: 0.83, blue: 0.46, alpha: 1.0)
        spireLight.intensity = 185
        spireLight.attenuationEndDistance = 5.2
        let lNode = SCNNode()
        lNode.light = spireLight
        lNode.position = v3(0.4, 2.8, 0.4)
        tower.addChildNode(lNode)
        pointLights.append(LightBinding(light: spireLight, maxIntensity: 210))

        root.addChildNode(tower)
    }

    private func buildBrickWalkupWithWaterTower() {
        let b = SCNNode()
        b.position = v3(1.20, 0, -1.25)

        let brickImg = ProceduralTextures.windowGridTexture(
            cols: 3, rows: 4,
            baseColor: UIColor(red: 0.48, green: 0.23, blue: 0.19, alpha: 1.0),
            litColors: [UIColor(red: 1.0, green: 0.88, blue: 0.56, alpha: 1.0), UIColor(red: 1.0, green: 0.72, blue: 0.36, alpha: 1.0)],
            litChance: 0.68, seed: 55
        )
        let bMat = SCNMaterial()
        bMat.lightingModel = .physicallyBased
        bMat.diffuse.contents = brickImg
        bMat.emission.contents = brickImg
        bMat.emission.intensity = 0.8
        emissives.append(EmissiveBinding(material: bMat, minIntensity: 0.12, maxIntensity: 1.05))

        let body = SCNNode(geometry: SCNBox(width: 1.45, height: 1.55, length: 1.25, chamferRadius: 0.02))
        body.geometry?.materials = [bMat]
        body.position = v3(0, 0.775, 0)
        body.castsShadow = true
        b.addChildNode(body)

        // Iconic NYC Wooden Rooftop Water Tower!
        let woodMat = pbrMaterial(color: UIColor(red: 0.45, green: 0.31, blue: 0.21, alpha: 1.0), roughness: 0.88)
        let barrel = SCNNode(geometry: SCNCylinder(radius: 0.22, height: 0.38))
        barrel.geometry?.materials = [woodMat]
        barrel.position = v3(0.28, 1.92, -0.15)
        b.addChildNode(barrel)
        let coneRoof = SCNNode(geometry: SCNCone(topRadius: 0.0, bottomRadius: 0.25, height: 0.16))
        coneRoof.geometry?.materials = [pbrMaterial(color: UIColor(red: 0.22, green: 0.24, blue: 0.28, alpha: 1.0), roughness: 0.75)]
        coneRoof.position = v3(0.28, 2.19, -0.15)
        b.addChildNode(coneRoof)
        for lx in [-0.12, 0.12] {
            let leg = SCNNode(geometry: SCNCylinder(radius: 0.02, height: 0.24))
            leg.geometry?.materials = [woodMat]
            leg.position = v3(0.28 + lx, 1.65, -0.15)
            b.addChildNode(leg)
        }

        // Broadway glowing marquee sign!
        let marqImg = ProceduralTextures.neonSignTexture(
            text: "NYC",
            background: UIColor(red: 0.18, green: 0.04, blue: 0.06, alpha: 1.0),
            glowColor: UIColor(red: 1.0, green: 0.76, blue: 0.22, alpha: 1.0),
            vertical: false
        )
        let marqMat = SCNMaterial()
        marqMat.lightingModel = .physicallyBased
        marqMat.diffuse.contents = marqImg
        marqMat.emission.contents = marqImg
        marqMat.emission.intensity = 1.6
        emissives.append(EmissiveBinding(material: marqMat, minIntensity: 0.35, maxIntensity: 1.9))
        let marq = SCNNode(geometry: SCNBox(width: 0.92, height: 0.34, length: 0.10, chamferRadius: 0.02))
        marq.geometry?.materials = [marqMat]
        marq.position = v3(-0.15, 0.75, 0.68)
        b.addChildNode(marq)

        let halo = makeGlowBillboard(color: UIColor(red: 1.0, green: 0.78, blue: 0.28, alpha: 1.0), size: 1.15)
        halo.position = v3(-0.15, 0.75, 0.78)
        b.addChildNode(halo)
        glowNodes.append(halo)

        root.addChildNode(b)
    }

    private func buildYellowCabAndSteam() {
        // Iconic NYC Yellow Cab
        taxiNode.position = v3(-0.4, 0, 0.75)
        let yellowMat = pbrMaterial(color: UIColor(red: 0.98, green: 0.76, blue: 0.10, alpha: 1.0), roughness: 0.32, metalness: 0.18)
        let darkGlass = pbrMaterial(color: UIColor(red: 0.14, green: 0.18, blue: 0.24, alpha: 1.0), roughness: 0.2)
        let chassis = SCNNode(geometry: SCNBox(width: 0.72, height: 0.20, length: 0.36, chamferRadius: 0.04))
        chassis.geometry?.materials = [yellowMat]
        chassis.position = v3(0, 0.16, 0)
        chassis.castsShadow = true
        taxiNode.addChildNode(chassis)

        let top = SCNNode(geometry: SCNBox(width: 0.40, height: 0.16, length: 0.32, chamferRadius: 0.04))
        top.geometry?.materials = [darkGlass]
        top.position = v3(-0.04, 0.32, 0)
        taxiNode.addChildNode(top)

        let signMat = pbrMaterial(color: .white, emission: UIColor(red: 1.0, green: 0.92, blue: 0.52, alpha: 1.0), emissionIntensity: 1.8)
        emissives.append(EmissiveBinding(material: signMat, minIntensity: 0.3, maxIntensity: 2.0))
        let sign = SCNNode(geometry: SCNBox(width: 0.12, height: 0.07, length: 0.18, chamferRadius: 0.01))
        sign.geometry?.materials = [signMat]
        sign.position = v3(-0.04, 0.43, 0)
        taxiNode.addChildNode(sign)

        let hLight = makeGlowBillboard(color: UIColor(red: 1.0, green: 0.95, blue: 0.76, alpha: 1.0), size: 0.48)
        hLight.position = v3(0.42, 0.16, 0)
        taxiNode.addChildNode(hLight)
        glowNodes.append(hLight)
        root.addChildNode(taxiNode)

        // Iconic rising NYC street steam puffs!
        for i in 0..<6 {
            let sp = SCNSphere(radius: 0.09)
            sp.segmentCount = 10
            sp.materials = [pbrMaterial(color: UIColor(white: 0.94, alpha: 1.0), roughness: 1.0)]
            let node = SCNNode(geometry: sp)
            root.addChildNode(node)
            steamPuffs.append((node, Double(i) / 6.0))
        }
    }

    func update(dt: Double, elapsed: Double, env: AtmosphereState) {
        let isWet = env.weather == .rain || env.weather == .gale
        roadMat.roughness.contents = CGFloat(isWet ? 0.34 : 0.64)
        roadMat.metalness.contents = CGFloat(isWet ? 0.16 : 0.08)

        if marqueePulse > 0 { marqueePulse = max(0, marqueePulse - dt * 1.4) }
        let boost = 1.0 + marqueePulse * 0.85

        for item in emissives {
            let v = item.minIntensity + (item.maxIntensity - item.minIntensity) * env.nightFactor
            item.material.emission.intensity = CGFloat(v * 0.74 * boost)
        }
        for halo in glowNodes {
            halo.opacity = CGFloat(min(0.40, (0.08 + env.nightFactor * 0.30) * boost))
        }
        for pl in pointLights {
            pl.light.intensity = CGFloat(pl.maxIntensity * max(0.32, env.nightFactor) * boost)
        }

        // Yellow cab cruising down Manhattan avenue
        taxiNode.position.x = Float(sin(elapsed * 0.48 + 0.6) * 1.55)

        // Rising street steam puffs
        for idx in steamPuffs.indices {
            steamPuffs[idx].age += dt * (0.35 + marqueePulse * 0.45)
            if steamPuffs[idx].age > 1.0 { steamPuffs[idx].age -= 1.0 }
            let a = steamPuffs[idx].age
            let n = steamPuffs[idx].node
            n.position = v3(-1.35 + a * (0.28 + env.windStrength * 0.6), 0.08 + a * 0.95, 1.45)
            let sc = Float(0.6 + a * 1.6)
            n.scale = SCNVector3(sc, sc, sc)
            n.opacity = CGFloat(sin(a * .pi) * 0.42)
        }
    }

    func triggerEasterEgg() -> String {
        marqueePulse = 1.0
        return L10n.string("Midtown sparkle! Broadway & spire lit up")
    }
}
