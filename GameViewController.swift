import UIKit
import SpriteKit

class GameViewController: UIViewController {
    override func viewDidLoad() {
        super.viewDidLoad()
        let skView = SKView(frame: self.view.frame)
        self.view = skView
        let scene = GameScene(size: skView.bounds.size)
        scene.scaleMode = .resizeFill
        skView.presentScene(scene)
    }
}

class GameScene: SKScene, SKPhysicsContactDelegate {
    var player: SKSpriteNode!
    let playerSize = CGSize(width: 50, height: 50)
    var platforms: [SKSpriteNode] = []
    let platformWidth: CGFloat = 100
    let platformHeight: CGFloat = 20
    let platformSpacing: CGFloat = 120
    var maxPlayerY: CGFloat = 0.0
    var scoreLabel: SKLabelNode!
    var score: Int = 0 {
        didSet {
            scoreLabel.text = "Счёт: \(score)"
        }
    }
    var difficulty: CGFloat = 1.0
    var springs: [SKSpriteNode] = []
    var enemies: [SKSpriteNode] = []
    var gameOver = false

    override func didMove(to view: SKView) {
        backgroundColor = .white
        physicsWorld.gravity = CGVector(dx: 0, dy: -2 * difficulty)
        physicsWorld.contactDelegate = self
        createPlayer()
        createInitialPlatforms()
        createScoreLabel()
    }
    
    func createScoreLabel() {
        scoreLabel = SKLabelNode(text: "Счёт: 0")
        scoreLabel.fontSize = 32
        scoreLabel.fontColor = .black
        scoreLabel.position = CGPoint(x: size.width/2, y: size.height - 80)
        scoreLabel.zPosition = 10
        addChild(scoreLabel)
    }

    func createPlayer() {
        player = SKSpriteNode(color: .green, size: playerSize)
        player.position = CGPoint(x: size.width/2, y: size.height/4)
        player.physicsBody = SKPhysicsBody(rectangleOf: playerSize)
        player.physicsBody?.allowsRotation = false
        player.physicsBody?.restitution = 0.0
        player.physicsBody?.contactTestBitMask = 1
        addChild(player)
        player.physicsBody?.applyImpulse(CGVector(dx: 0, dy: 300 * difficulty))
        maxPlayerY = player.position.y
    }
    
    func createInitialPlatforms() {
        for i in 0..<8 {
            let y = CGFloat(i) * platformSpacing + 100
            createPlatform(y: y)
        }
    }

    func createPlatform(y: CGFloat) {
        let x = CGFloat.random(in: platformWidth/2...(size.width - platformWidth/2))
        let platform = SKSpriteNode(color: .brown, size: CGSize(width: platformWidth, height: platformHeight))
        platform.position = CGPoint(x: x, y: y)
        platform.physicsBody = SKPhysicsBody(rectangleOf: platform.size)
        platform.physicsBody?.isDynamic = false
        platform.physicsBody?.categoryBitMask = 1
        // 25% платформ исчезает после прыжка
        if Int.random(in: 0..<4) == 0 {
            platform.name = "breakable"
            platform.color = .gray
        } else {
            // 10% шанс добавить бонус-пружину
            if Int.random(in: 0..<10) == 0 {
                createSpring(on: platform)
            }
        }
        addChild(platform)
        platforms.append(platform)
        // Враги: появляются на высоте выше 3000 по игре
        if score > 300 && Int.random(in: 0..<10) == 0 {
            createEnemy(above: y)
        }
    }
    
    func createSpring(on platform: SKSpriteNode) {
        let spring = SKSpriteNode(color: .yellow, size: CGSize(width: 30, height: 16))
        spring.position = CGPoint(x: 0, y: platform.size.height/2 + 8)
        spring.name = "spring"
        platform.addChild(spring)
        springs.append(spring)
    }
    
    func createEnemy(above y: CGFloat) {
        let enemy = SKSpriteNode(color: .red, size: CGSize(width: 40, height: 40))
        enemy.position = CGPoint(x: CGFloat.random(in: 40...(size.width-40)), y: y + 40)
        enemy.name = "enemy"
        let moveLeft = SKAction.moveBy(x: -50, y: 0, duration: 0.7)
        let moveRight = SKAction.moveBy(x: 50, y: 0, duration: 0.7)
        let seq = SKAction.sequence([moveLeft, moveRight])
        enemy.run(SKAction.repeatForever(seq))
        enemy.physicsBody = SKPhysicsBody(rectangleOf: enemy.size)
        enemy.physicsBody?.isDynamic = false
        enemy.physicsBody?.categoryBitMask = 2
        addChild(enemy)
        enemies.append(enemy)
    }

    override func update(_ currentTime: TimeInterval) {
        if gameOver { return }
        if player.position.y > maxPlayerY {
            let dy = player.position.y - maxPlayerY
            maxPlayerY = player.position.y
            score = Int(maxPlayerY / 10)
            cameraMoveUp(by: dy)
            if score % 40 == 0 && difficulty < 3.0 {
                difficulty += 0.2
                physicsWorld.gravity = CGVector(dx: 0, dy: -2 * difficulty)
            }
        }
        removeOffscreenPlatforms()
        addNewPlatformsIfNecessary()
        
        if player.position.y < camera?.position.y ?? 0 - size.height/2 {
            showGameOver()
        }
        enemies = enemies.filter { enemy in
            if enemy.position.y < -100 {
                enemy.removeFromParent()
                return false
            }
            return true
        }
    }

    func cameraMoveUp(by dy: CGFloat) {
        self.enumerateChildNodes(withName: "*") { node, _ in
            node.position.y -= dy
        }
    }
    
    func removeOffscreenPlatforms() {
        platforms = platforms.filter { platform in
            if platform.position.y < -(platformHeight) {
                platform.removeFromParent()
                return false
            }
            return true
        }
    }

    func addNewPlatformsIfNecessary() {
        guard let lastY = platforms.last?.position.y else { return }
        while lastY < player.position.y + size.height {
            createPlatform(y: lastY + platformSpacing)
        }
    }

    func didBegin(_ contact: SKPhysicsContact) {
        var playerNode: SKSpriteNode?
        var objectNode: SKNode?
        if let nodeA = contact.bodyA.node as? SKSpriteNode, let nodeB = contact.bodyB.node as? SKSpriteNode {
            if nodeA == player {
                playerNode = nodeA
                objectNode = nodeB
            } else if nodeB == player {
                playerNode = nodeB
                objectNode = nodeA
            }
        }
        guard let _ = playerNode, let object = objectNode else { return }
        if let platform = object as? SKSpriteNode, platforms.contains(platform) {
            if abs(player.physicsBody!.velocity.dy) < 10 {
                player.physicsBody?.velocity = CGVector(dx: 0, dy: 600 * difficulty)
                splashAnimation()
                if platform.name == "breakable" {
                    platform.removeFromParent()
                    platforms.removeAll(where: { $0 == platform })
                }
            }
        }
        // Столкновение с пружиной
        if object.name == "spring" {
            player.physicsBody?.velocity = CGVector(dx: 0, dy: 1200 * difficulty)
            object.removeFromParent()
            if let parent = object.parent as? SKSpriteNode {
                springs.removeAll { $0 == object }
                splashAnimation()
                parent.removeAllChildren()
            }
        }
        // Столкновение с врагом — game over
        if object.name == "enemy" && !gameOver {
            showGameOver()
        }
    }

    func splashAnimation() {
        let action = SKAction.sequence([
            SKAction.scaleY(to: 1.1, duration: 0.07),
            SKAction.scaleY(to: 1.0, duration: 0.07)
        ])
        player.run(action)
    }

    func showGameOver() {
        gameOver = true
        let label = SKLabelNode(text: "GAME OVER")
        label.fontSize = 56
        label.fontColor = .red
        label.position = CGPoint(x: size.width/2, y: maxPlayerY)
        addChild(label)
        scene?.isPaused = true
    }
    
    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touches.first else { return }
        let location = touch.location(in: self)
        player.position.x = location.x
    }
}
