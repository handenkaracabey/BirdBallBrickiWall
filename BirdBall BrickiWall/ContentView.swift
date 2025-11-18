

import SwiftUI
import Combine


// MARK: - Toast Notification System
struct BirdBallAlert: Identifiable {
    let id = UUID()
    let message: String
    let score: Int
    let color: Color
    let birdName: String?
}

struct AlertView: View {
    let alert: BirdBallAlert
    
    var body: some View {
        HStack(spacing: 12) {
            if let birdName = alert.birdName {
                Image(birdName)
                    .resizable()
                    .frame(width: 30, height: 30)
            } else {
                Image(systemName: "bird.fill")
                    .font(.system(size: 20))
                    .foregroundColor(.yellow)
            }
            
            VStack(alignment: .leading, spacing: 2) {
                Text(alert.message)
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                
                Text("+\(alert.score) points")
                    .font(.system(size: 16, weight: .black, design: .rounded))
                    .foregroundColor(.white)
            }
            
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(
            LinearGradient(
                gradient: Gradient(colors: [
                    alert.color.opacity(0.8),
                    alert.color.opacity(0.4)
                ]),
                startPoint: .leading,
                endPoint: .trailing
            )
        )
        .cornerRadius(15)
        .overlay(
            RoundedRectangle(cornerRadius: 15)
                .stroke(alert.color.opacity(0.6), lineWidth: 2)
        )
        .shadow(color: alert.color.opacity(0.5), radius: 8, x: 0, y: 4)
        .padding(.horizontal, 20)
    }
}

struct BirdBallView: View {
    @Binding var currentScreen: ContentView.GameScreen
    @Binding var highScore: Int
    @Binding var unlockedLevels: Int
    @Binding var birdEnergy: Int
    @Binding var achievements: [Achievement]
    
    let startingLevel: Int
    
    @State private var brickiWalls: [BrickiWal] = []
    @State private var birdBall = CGPoint(x: 0, y: 0)
    @State private var ballStriker = CGPoint(x: 0, y: 0)
    @State private var ballVelocity = CGSize(width: 3, height: -3)
    @State private var score = 0
    @State private var timeRemaining = 60
    @State private var gameTimer: Timer?
    @State private var ballTimer: Timer?
    @State private var isGameActive = false
    @State private var isPaused = false
    @State private var currentLevel: Int
    @State private var ballsRemaining = 3
    @State private var powerUps: [PowerUp] = []
    @State private var currentStrikerWidth: CGFloat = 100
    @State private var showLevelComplete = false
    @State private var showGameOver = false
    @State private var showPauseMenu = false
    
    // Alert notifications
    @State private var alerts: [BirdBallAlert] = []
    
    // Bird Collection System
    @State private var savedBirds: [SavedBird] = []
    @State private var birdNestCenter: CGPoint = .zero
    @State private var nestRadius: CGFloat = 60
    @State private var nestAngle: Double = 0
    @State private var showBirdNest = false
    @State private var nestTimer: Timer?
    
    let StrikerHeight: CGFloat = 20
    let ballSize: CGFloat = 30
    let wallWidth: CGFloat = 50
    let wallHeight: CGFloat = 25
    
    private var screenWidth: CGFloat { UIScreen.main.bounds.width }
    private var screenHeight: CGFloat { UIScreen.main.bounds.height }
    
    var ballImageName: String {
        switch currentLevel {
        case 1: return "quantum_ball_blue"
        case 2: return "quantum_ball_green"
        case 3: return "quantum_ball_orange"
        case 4: return "quantum_ball_purple"
        case 5: return "quantum_ball_red"
        default: return "quantum_ball"
        }
    }
    
    init(currentScreen: Binding<ContentView.GameScreen>,
         highScore: Binding<Int>,
         unlockedLevels: Binding<Int>,
         birdEnergy: Binding<Int>,
         achievements: Binding<[Achievement]>,
         startingLevel: Int = 1) {
        self._currentScreen = currentScreen
        self._highScore = highScore
        self._unlockedLevels = unlockedLevels
        self._birdEnergy = birdEnergy
        self._achievements = achievements
        self.startingLevel = startingLevel
        self._currentLevel = State(initialValue: startingLevel)
        
        // Initialize bird nest center
        let screenWidth = UIScreen.main.bounds.width
        let screenHeight = UIScreen.main.bounds.height
        self._birdNestCenter = State(initialValue: CGPoint(x: screenWidth - 80, y: screenHeight / 2))
    }
    
    private let levelConfigs = [
        (wallCount: 4, timeLimit: 60, targetScore: 40, hasBirds: false),
        (wallCount: 8, timeLimit: 75, targetScore: 160, hasBirds: true),
        (wallCount: 15, timeLimit: 90, targetScore: 450, hasBirds: true),
        (wallCount: 20, timeLimit: 105, targetScore: 800, hasBirds: true),
        (wallCount: 25, timeLimit: 120, targetScore: 1250, hasBirds: true)
    ]
    
    var body: some View {
        ZStack {
            // Background
            BirdBallBackground()
            
            // Game Elements
            gameElementsLayer
            
            // Bird Nest (Visual Only)
            birdNestLayer
            
            // UI Overlay
            uiOverlayLayer
            
            // Alert Notifications
            alertLayer
            
            // Popups
            popupsLayer
        }
        .onAppear {
            setupLevel()
        }
        .onDisappear {
            stopGame()
        }
        .gesture(dragGesture)
        .ignoresSafeArea()
    }
    
    // MARK: - Bird Nest Layer (Visual Only)
    private var birdNestLayer: some View {
        ZStack {
            if showBirdNest {
                // Bird Nest Background
                Circle()
                    .fill(
                        RadialGradient(
                            gradient: Gradient(colors: [.yellow.opacity(0.3), .orange.opacity(0.1)]),
                            center: .center,
                            startRadius: 0,
                            endRadius: nestRadius
                        )
                    )
                    .frame(width: nestRadius * 2, height: nestRadius * 2)
                    .position(birdNestCenter)
                    .overlay(
                        Circle()
                            .stroke(LinearGradient(
                                gradient: Gradient(colors: [.yellow, .orange]),
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ), lineWidth: 3)
                            .frame(width: nestRadius * 2, height: nestRadius * 2)
                            .position(birdNestCenter)
                    )
                
                // Saved Birds moving in circle
                ForEach(savedBirds) { bird in
                    Image(bird.type.birdName ?? "")
                        .resizable()
                        .frame(width: 25, height: 25)
                        .position(bird.position)
                        .shadow(color: .yellow, radius: 3)
                }
                
                // Center Icon
                Image(systemName: "bird.fill")
                    .font(.system(size: 20))
                    .foregroundColor(.yellow)
                    .position(birdNestCenter)
            }
        }
    }
    
    // MARK: - Game Elements Layer
    private var gameElementsLayer: some View {
        ZStack {
            // BrickiWalls - Using Wall Images
            ForEach(brickiWalls) { wall in
                if !wall.isDestroyed {
                    BrickiWalView(wall: wall)
                        .position(wall.position)
                        .padding(.top, 30)
                }
            }
            
            // Power-ups
            ForEach(powerUps) { powerUp in
                PowerUpView(powerUp: powerUp)
            }

            Image(ballImageName)
                .resizable()
                .frame(width: ballSize, height: ballSize)
                .position(birdBall)
                .shadow(color: .blue, radius: 8)
            
            // Ball Striker
            Capsule()
                .fill(
                    LinearGradient(
                        gradient: Gradient(colors: [.green, .orange, .cyan]),
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .frame(width: currentStrikerWidth, height: StrikerHeight)
                .position(ballStriker)
                .shadow(color: .blue, radius: 5)
        }
    }
    
    // MARK: - UI Overlay Layer
    private var uiOverlayLayer: some View {
        VStack(spacing: 0) {
            // Top Bar
            VStack(spacing: 8){
                HStack {
                    IconButton(icon: "chevron.left", color: .gray) {
                        showPauseMenu = true
                    }
                    
                    Spacer()
                    
                    // Bird Counter
                    if showBirdNest {
                        HStack(spacing: 6) {
                            Image(systemName: "bird.fill")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundColor(.yellow)
                            
                            Text("\(savedBirds.count)")
                                .font(.system(size: 16, weight: .bold, design: .rounded))
                                .foregroundColor(.white)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Color.black.opacity(0.7))
                        .cornerRadius(10)
                        .overlay(
                            RoundedRectangle(cornerRadius: 10)
                                .stroke(Color.yellow.opacity(0.3), lineWidth: 1)
                        )
                    }
                    
                    IconButton(icon: isPaused ? "play.fill" : "pause.fill", color: .gray) {
                        togglePause()
                    }
                }
                
                // Stats
                HStack {
                    GameStat(icon: "star.fill", value: "\(score)", color: .yellow)
                    GameStat(icon: "clock", value: "\(timeRemaining)s", color: .green)
                    GameStat(icon: "circle.fill", value: "\(ballsRemaining)", color: .cyan)
                    GameStat(icon: "number", value: "\(currentLevel)", color: .orange)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 60)
            .padding(.bottom, 20)
            
            Spacer()
            
            // Start Button
            if !isGameActive && !showLevelComplete && !showGameOver {
                VStack(spacing: 15) {
                    Text(currentLevel > 1 ? "LEVEL \(currentLevel)" : "READY FOR BIRDBALL BRICKYWALL?")
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                        .multilineTextAlignment(.center)
                    
                    IconButton(icon: "play.circle.fill", title: "START", color: .green) {
                        startGame()
                    }
                }
                .padding(.bottom, 50)
            }
            
            Spacer()
            
            // Bottom Spacer for Striker
            Color.clear
                .frame(height: 50)
        }
        .padding(.top, 30)
    }
    
    // MARK: - Alert Layer
    private var alertLayer: some View {
        VStack {
            ForEach(alerts) { alert in
                AlertView(alert: alert)
                    .transition(.asymmetric(
                        insertion: .move(edge: .top).combined(with: .opacity),
                        removal: .opacity.combined(with: .scale(scale: 0.8))
                    ))
            }
            Spacer()
        }
        .padding(.top, 60)
        .animation(.spring(response: 0.6, dampingFraction: 0.8), value: alerts.count)
    }
    
    // MARK: - Popups Layer
    private var popupsLayer: some View {
        ZStack {
            if showLevelComplete {
                LevelCompletePopup(
                    level: currentLevel,
                    score: score,
                    timeBonus: timeRemaining * 10,
                    targetScore: levelConfigs[currentLevel-1].targetScore,
                    onContinue: {
                        proceedToNextLevel()
                    }
                )
            }
            
            if showGameOver {
                GameOverPopup(
                    score: score,
                    highScore: highScore,
                    level: currentLevel,
                    onRestart: {
                        restartGame()
                    },
                    onMenu: {
                        currentScreen = .mainMenu
                    }
                )
            }
            
            if showPauseMenu {
                PauseMenu(
                    onResume: {
                        showPauseMenu = false
                        togglePause()
                    },
                    onRestart: {
                        showPauseMenu = false
                        restartGame()
                    },
                    onMenu: {
                        currentScreen = .mainMenu
                    }
                )
            }
        }
    }
    
    // MARK: - Drag Gesture
    private var dragGesture: some Gesture {
        DragGesture()
            .onChanged { value in
                guard !isPaused else { return }
                let newX = max(currentStrikerWidth/2, min(value.location.x, screenWidth - currentStrikerWidth/2))
                ballStriker.x = newX
                
                if !isGameActive {
                    birdBall.x = newX
                }
            }
    }
    
    // MARK: - Game Logic Functions
    func setupLevel() {
        brickiWalls.removeAll()
        powerUps.removeAll()
        alerts.removeAll()
        savedBirds.removeAll()
        showBirdNest = false
        
        let config = levelConfigs[currentLevel - 1]
        let wallCount = config.wallCount
        timeRemaining = config.timeLimit
        
        // Setup bird nest position
        birdNestCenter = CGPoint(x: screenWidth - 80, y: screenHeight / 2)
        nestRadius = 60
        nestAngle = 0
        
        let rows = Int(ceil(Double(wallCount) / 6.0))
        let cols = min(6, wallCount)
        let spacing: CGFloat = 8
        let startY: CGFloat = 180
        let totalWidth = (wallWidth + spacing) * CGFloat(cols) - spacing
        let startX = (screenWidth - totalWidth) / 2
        
        for row in 0..<rows {
            for col in 0..<cols {
                if (row * cols + col) >= wallCount { break }
                
                let x = startX + CGFloat(col) * (wallWidth + spacing)
                let y = startY + CGFloat(row) * (wallHeight + spacing)
                
                let wallType = getWallTypeForPosition(row: row, col: col, totalRows: rows)
                
                brickiWalls.append(BrickiWal(
                    id: UUID(),
                    position: CGPoint(x: x, y: y),
                    wallType: wallType,
                    isDestroyed: false
                ))
            }
        }
        
        // Initial positions
        birdBall = CGPoint(x: screenWidth / 2, y: screenHeight - 100)
        ballStriker = CGPoint(x: screenWidth / 2, y: screenHeight - 60)
        ballVelocity = CGSize(width: 3, height: -3)
        isGameActive = false
        currentStrikerWidth = 100
        showLevelComplete = false
        showGameOver = false
        ballsRemaining = 3
        score = 0
    }
    
    private func getWallTypeForPosition(row: Int, col: Int, totalRows: Int) -> BrickiWalType {
        let config = levelConfigs[currentLevel - 1]
        let hasBirds = config.hasBirds
        
        if hasBirds {
            let birdChance = 0.3
            
            if Double.random(in: 0...1) < birdChance {
                let birdTypes: [BrickiWalType] = [.sparrow, .parrot, .eagle, .hummingbird, .owl]
                return birdTypes.randomElement() ?? .red
            }
        }
        
        if currentLevel >= 3 && row == 0 && col % 3 == 0 {
            return .golden
        }
        else if currentLevel >= 2 && (row + col) % 4 == 0 {
            return .silver
        }
        else if (row + col) % 3 == 0 {
            return .blue
        }
        else if (row + col) % 2 == 0 {
            return .green
        }
        else {
            return .red
        }
    }
    
    // MARK: - Wall Collision
    func handleWallCollision(at index: Int) {
        let wall = brickiWalls[index]
        let points = wall.wallType.points * currentLevel
        
        // Create alert notification before processing collision
        showAlertForWall(wall.wallType, points: points)
        
        // Save bird if it's a bird wall
        if let birdName = wall.wallType.birdName {
            saveBird(type: wall.wallType, originalPosition: wall.position)
        }
        
        // Different behaviors based on wall type
        switch wall.wallType {
        case .silver:
            if currentLevel >= 4 && Double.random(in: 0...1) > 0.3 {
                score += points / 2
            } else {
                brickiWalls[index].isDestroyed = true
                score += points
            }
        case .golden:
            brickiWalls[index].isDestroyed = true
            score += points
            birdEnergy += 5 * currentLevel
            spawnPowerUp(at: wall.position)
        default:
            brickiWalls[index].isDestroyed = true
            score += points
            
            if wall.wallType.birdName != nil && Double.random(in: 0...1) > 0.7 {
                spawnPowerUp(at: wall.position)
            } else if wall.wallType.birdName == nil && Double.random(in: 0...1) > 0.9 {
                spawnPowerUp(at: wall.position)
            }
        }
        
        ballVelocity.height *= -1
        
        // Check if ALL walls are destroyed
        if brickiWalls.allSatisfy({ $0.isDestroyed }) {
            allWallsDestroyed()
        }
    }
    
    // MARK: - All Walls Destroyed
    private func allWallsDestroyed() {
        // Directly proceed to level complete
        levelComplete()
    }
    
    // MARK: - Bird Saving Function
    private func saveBird(type: BrickiWalType, originalPosition: CGPoint) {
        guard let birdName = type.birdName else { return }
        
        let newBird = SavedBird(
            id: UUID(),
            type: type,
            birdName: birdName,
            position: birdNestCenter,
            angle: Double(savedBirds.count) * (2 * .pi / Double(max(1, savedBirds.count + 1))),
            originalPosition: originalPosition
        )
        
        savedBirds.append(newBird)
        
        // Show bird saved alert
        let savedAlert = BirdBallAlert(
            message: "\(birdName.capitalized) Saved!",
            score: 0,
            color: .yellow,
            birdName: birdName
        )
        alerts.append(savedAlert)
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            if let index = alerts.firstIndex(where: { $0.id == savedAlert.id }) {
                alerts.remove(at: index)
            }
        }
        
        // Show bird nest and start animation if first bird
        if !showBirdNest {
            showBirdNest = true
            startBirdNestAnimation()
        } else {
            updateBirdPositions()
        }
    }
    
    // MARK: - Bird Nest Animation
    private func startBirdNestAnimation() {
        nestTimer = Timer.scheduledTimer(withTimeInterval: 0.016, repeats: true) { _ in
            if !isPaused && showBirdNest {
                nestAngle += 0.02 // Clockwise rotation
                if nestAngle >= 2 * .pi {
                    nestAngle = 0
                }
                updateBirdPositions()
            }
        }
    }
    
    private func updateBirdPositions() {
        for index in savedBirds.indices {
            let angle = savedBirds[index].angle + nestAngle
            let x = birdNestCenter.x + nestRadius * cos(angle)
            let y = birdNestCenter.y + nestRadius * sin(angle)
            savedBirds[index].position = CGPoint(x: x, y: y)
        }
    }
    
    // MARK: - Game Control Functions
    func startGame() {
        isGameActive = true
        isPaused = false
        
        gameTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in
            if !isPaused && isGameActive {
                timeRemaining -= 1
                if timeRemaining <= 0 {
                    endGame()
                }
            }
        }
        
        ballTimer = Timer.scheduledTimer(withTimeInterval: 0.016, repeats: true) { _ in
            if !isPaused && isGameActive {
                updateBallPosition()
            }
        }
        
        // Start bird nest animation if needed
        if showBirdNest {
            startBirdNestAnimation()
        }
    }
    
    func togglePause() {
        isPaused.toggle()
        if isPaused {
            gameTimer?.invalidate()
            ballTimer?.invalidate()
            nestTimer?.invalidate()
        } else if isGameActive {
            startGame()
        }
    }
    
    func updateBallPosition() {
        birdBall.x += ballVelocity.width
        birdBall.y += ballVelocity.height
        
        // Wall collisions
        if birdBall.x <= ballSize/2 || birdBall.x >= screenWidth - ballSize/2 {
            ballVelocity.width *= -1
            birdBall.x = max(ballSize/2, min(birdBall.x, screenWidth - ballSize/2))
        }
        
        if birdBall.y <= ballSize/2 {
            ballVelocity.height *= -1
            birdBall.y = max(ballSize/2, birdBall.y)
        }
        
        // Striker collision
        if birdBall.y >= ballStriker.y - StrikerHeight/2 - ballSize/2 &&
            birdBall.y <= ballStriker.y + StrikerHeight/2 &&
            birdBall.x >= ballStriker.x - currentStrikerWidth/2 &&
            birdBall.x <= ballStriker.x + currentStrikerWidth/2 {
            
            ballVelocity.height = -abs(ballVelocity.height)
            let relativePosition = (birdBall.x - ballStriker.x) / (currentStrikerWidth/2)
            ballVelocity.width = relativePosition * 6
        }
        
        // Bottom boundary - lose ball
        if birdBall.y >= screenHeight {
            ballsRemaining -= 1
            if ballsRemaining <= 0 {
                endGame()
            } else {
                resetBall()
            }
        }
        
        // BrickiWall collisions
        for index in brickiWalls.indices where !brickiWalls[index].isDestroyed {
            let wall = brickiWalls[index]
            
            if birdBall.x >= wall.position.x - wallWidth/2 &&
                birdBall.x <= wall.position.x + wallWidth/2 &&
                birdBall.y >= wall.position.y - wallHeight/2 &&
                birdBall.y <= wall.position.y + wallHeight/2 {
                
                handleWallCollision(at: index)
                break
            }
        }
        
        // Power-up collisions
        for (index, powerUp) in powerUps.enumerated() {
            if birdBall.x >= powerUp.position.x - 15 &&
                birdBall.x <= powerUp.position.x + 15 &&
                birdBall.y >= powerUp.position.y - 15 &&
                birdBall.y <= powerUp.position.y + 15 {
                
                applyPowerUp(powerUp)
                powerUps.remove(at: index)
                break
            }
        }
        
        // Update power-up positions
        for index in powerUps.indices {
            powerUps[index].position.y += 2
            
            if powerUps[index].position.y > screenHeight {
                powerUps.remove(at: index)
                break
            }
        }
    }
    
    func resetBall() {
        birdBall = CGPoint(x: ballStriker.x, y: ballStriker.y - 30)
        ballVelocity = CGSize(width: 3, height: -3)
        isGameActive = false
    }
    
    func spawnPowerUp(at position: CGPoint) {
        let types: [PowerUpType] = [.timeFreeze, .extraBall, .slowMotion, .speedBoost, .StrikerExpand]
        if let randomType = types.randomElement() {
            powerUps.append(PowerUp(
                id: UUID(),
                position: position,
                type: randomType,
                color: randomType.color
            ))
        }
    }
    
    func applyPowerUp(_ powerUp: PowerUp) {
        switch powerUp.type {
        case .timeFreeze:
            timeRemaining += 10
        case .extraBall:
            ballsRemaining += 1
        case .slowMotion:
            ballVelocity.width *= 0.7
            ballVelocity.height *= 0.7
        case .speedBoost:
            ballVelocity.width *= 1.3
            ballVelocity.height *= 1.3
        case .StrikerExpand:
            currentStrikerWidth = min(200, currentStrikerWidth + 30)
            DispatchQueue.main.asyncAfter(deadline: .now() + 5) {
                currentStrikerWidth = max(80, currentStrikerWidth - 30)
            }
        }
    }
    
    func levelComplete() {
        stopGame()
        let timeBonus = timeRemaining * 10
        score += timeBonus
        birdEnergy += 50 * currentLevel
        
        if currentLevel == unlockedLevels && unlockedLevels < 5 {
            unlockedLevels += 1
            unlockAchievement(named: "Level \(currentLevel) Master")
        }
        
        if score > highScore {
            highScore = score
            unlockAchievement(named: "BirdBall Champion")
        }
        
        showLevelComplete = true
    }
    
    func endGame() {
        stopGame()
        birdEnergy += max(10, score / 100)
        
        if score > highScore {
            highScore = score
        }
        
        showGameOver = true
    }
    
    func stopGame() {
        gameTimer?.invalidate()
        ballTimer?.invalidate()
        nestTimer?.invalidate()
        isGameActive = false
    }
    
    func proceedToNextLevel() {
        showLevelComplete = false
        if currentLevel < 5 {
            currentLevel += 1
            setupLevel()
        } else {
            endGame()
        }
    }
    
    func restartGame() {
        showGameOver = false
        score = 0
        ballsRemaining = 3
        setupLevel()
    }

    func unlockAchievement(named name: String) {
        if !achievements.contains(where: { $0.name == name }) {
            achievements.append(Achievement(name: name, date: Date()))
        }
    }
    
    // MARK: - Alert Notification Function
    private func showAlertForWall(_ wallType: BrickiWalType, points: Int) {
        let alert: BirdBallAlert
        
        switch wallType {
        case .sparrow:
            alert = BirdBallAlert(
                message: "Sparrow Reveal!",
                score: points,
                color: .blue,
                birdName: "sparrow"
            )
        case .parrot:
            alert = BirdBallAlert(
                message: "Parrot Freed!",
                score: points,
                color: .green,
                birdName: "parrot"
            )
        case .eagle:
            alert = BirdBallAlert(
                message: "Eagle Soars!",
                score: points,
                color: .orange,
                birdName: "eagle"
            )
        case .hummingbird:
            alert = BirdBallAlert(
                message: "Hummingbird Flies!",
                score: points,
                color: .red,
                birdName: "snake"
            )
        case .owl:
            alert = BirdBallAlert(
                message: "Owl Wisdom!",
                score: points,
                color: .purple,
                birdName: "owl"
            )
        case .golden:
            alert = BirdBallAlert(
                message: "Golden Wall!",
                score: points,
                color: .yellow,
                birdName: nil
            )
        case .silver:
            alert = BirdBallAlert(
                message: "Silver Wall!",
                score: points,
                color: .gray,
                birdName: nil
            )
        case .blue:
            alert = BirdBallAlert(
                message: "Blue Power!",
                score: points,
                color: .blue,
                birdName: nil
            )
        case .green:
            alert = BirdBallAlert(
                message: "Green Energy!",
                score: points,
                color: .green,
                birdName: nil
            )
        case .red:
            alert = BirdBallAlert(
                message: "Red Force!",
                score: points,
                color: .red,
                birdName: nil
            )
        }
        
        alerts.append(alert)
        
        // Auto-remove alert after 3 seconds
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
            if let index = alerts.firstIndex(where: { $0.id == alert.id }) {
                alerts.remove(at: index)
            }
        }
    }
}

// MARK: - BrickiWal Types with Birds
enum BrickiWalType {
    case red, green, blue, silver, golden
    case sparrow, parrot, eagle, hummingbird, owl
    
    var points: Int {
        switch self {
        case .red: return 10
        case .green: return 15
        case .blue: return 20
        case .silver: return 30
        case .golden: return 50
        case .sparrow: return 25
        case .parrot: return 35
        case .eagle: return 45
        case .hummingbird: return 40
        case .owl: return 55
        }
    }
    
    var birdName: String? {
        switch self {
        case .sparrow: return "sparrow"
        case .parrot: return "parrot"
        case .eagle: return "eagle"
        case .hummingbird: return "snake"
        case .owl: return "owl"
        default: return nil
        }
    }
}

// MARK: - BrickiWal Model
struct BrickiWal: Identifiable {
    let id: UUID
    var position: CGPoint
    let wallType: BrickiWalType
    var isDestroyed: Bool
}


// MARK: - BrickiWal View
struct BrickiWalView: View {
    let wall: BrickiWal
    
    var body: some View {
        Group {
            switch wall.wallType {
            case .red:
                Image("brick_red")
                    .resizable()
                    .frame(width: 50, height: 40)
            case .green:
                Image("brick_green")
                    .resizable()
                    .frame(width: 50, height: 40)
            case .blue:
                Image("brick_blue")
                    .resizable()
                    .frame(width: 50, height: 40)
            case .silver:
                Image("brick_silver")
                    .resizable()
                    .frame(width: 50, height: 40)
            case .golden:
                Image("brick_golden")
                    .resizable()
                    .frame(width: 50, height: 40)
            case .sparrow:
                ZStack {
                    Image("brick_blue")
                        .resizable()
                        .frame(width: 50, height: 40)
                    Image("sparrow")
                        .resizable()
                        .frame(width: 30, height: 25)
                        .offset(y: -5)
                }
            case .parrot:
                ZStack {
                    Image("brick_green")
                        .resizable()
                        .frame(width: 50, height: 40)
                    Image("parrot")
                        .resizable()
                        .frame(width: 35, height: 28)
                        .offset(y: -5)
                }
            case .eagle:
                ZStack {
                    Image("brick_silver")
                        .resizable()
                        .frame(width: 50, height: 40)
                    Image("eagle")
                        .resizable()
                        .frame(width: 32, height: 26)
                        .offset(y: -5)
                }
            case .hummingbird:
                ZStack {
                    Image("brick_red")
                        .resizable()
                        .frame(width: 50, height: 40)
                    Image("snake")
                        .resizable()
                        .frame(width: 25, height: 20)
                        .offset(y: -5)
                }
            case .owl:
                ZStack {
                    Image("brick_golden")
                        .resizable()
                        .frame(width: 50, height: 40)
                    Image("owl")
                        .resizable()
                        .frame(width: 28, height: 30)
                        .offset(y: -5)
                }
            }
        }
        .shadow(color: .black.opacity(0.3), radius: 2, x: 0, y: 2)
    }
}

// MARK: - SavedBird Model
struct SavedBird: Identifiable {
    let id: UUID
    let type: BrickiWalType
    let birdName: String
    var position: CGPoint
    var angle: Double
    let originalPosition: CGPoint
}

// MARK: - Background
struct BirdBallBackground: View {
    @State private var pulsate = false
    
    var body: some View {
        ZStack {
            // Background Image from Assets
            GeometryReader { geometry in
                Image("birdball_background")
                    .resizable()
                    .scaledToFill()
                    .frame(width: geometry.size.width, height: geometry.size.height)
                    .overlay(Color.black.opacity(0.2))
                    .ignoresSafeArea()
            }
            .ignoresSafeArea()
            
            // Animated effect
            Circle()
                .fill(
                    RadialGradient(
                        gradient: Gradient(colors: [
                            Color(red: 0.2, green: 0.4, blue: 0.6).opacity(0.4),
                            Color(red: 0.1, green: 0.2, blue: 0.4).opacity(0.1),
                            .clear
                        ]),
                        center: .center,
                        startRadius: 0,
                        endRadius: 300
                    )
                )
                .frame(width: 600, height: 600)
                .position(x: 100, y: 150)
                .scaleEffect(pulsate ? 1.2 : 0.8)
                .animation(.easeInOut(duration: 8).repeatForever(autoreverses: true), value: pulsate)
            
            // Stars with twinkling effect
            ForEach(0..<50, id: \.self) { index in
                StarView()
            }
        }
        .onAppear {
            pulsate = true
        }
    }
}

// MARK: - Splash View
struct SplashView: View {
    @State private var isActive = false
    @State private var size = 0.8
    @State private var opacity = 0.5

    var body: some View {
        if isActive {
            ContentView()
        } else {
            ZStack {
                // Background Image from Assets
                GeometryReader { geometry in
                    Image("birdball_background")
                        .resizable()
                        .scaledToFill()
                        .frame(width: geometry.size.width, height: geometry.size.height)
                    
                        .ignoresSafeArea()
                }
                .ignoresSafeArea()

                // Animated particles
                ForEach(0..<20, id: \.self) { index in
                    ParticleView()
                }

                VStack {
                    // App Icon with effect
     
                    Text("BIRDBALL BRICKIWAL")
                        .font(.system(size: 30, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                        .shadow(color: .blue, radius: 10)
                        .padding(.top, 20)

                    Text("Smash Walls, Save Birds!")
                        .font(.title3)
                        .fontWeight(.medium)
                        .foregroundColor(.white)
                        .padding(.top, 5)
                }
                .scaleEffect(size)
                .opacity(opacity)
                .onAppear {
                    withAnimation(.easeIn(duration: 1.2)) {
                        self.size = 1.0
                        self.opacity = 1.0
                    }
                }
            }
            .onAppear {
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                    withAnimation {
                        self.isActive = true
                    }
                }
            }
        }
    }
}

// MARK: - ContentView
struct ContentView: View {
    @State private var currentScreen: GameScreen = .mainMenu
    @State private var highScore: Int = UserDefaults.standard.integer(forKey: "highScore")
    @State private var unlockedLevels: Int = max(1, UserDefaults.standard.integer(forKey: "unlockedLevels"))
    @State private var birdEnergy: Int = UserDefaults.standard.integer(forKey: "birdEnergy")
    @State private var achievements: [Achievement] = []
    @State private var selectedLevel: Int = 1
    
    enum GameScreen {
        case mainMenu, game, levels, upgrades, achievements
    }
    
    var body: some View {
        ZStack {
            // Background
            BirdBallBackground()
            
            switch currentScreen {
            case .mainMenu:
                MainMenuView(
                    currentScreen: $currentScreen,
                    highScore: highScore,
                    birdEnergy: birdEnergy,
                    unlockedLevels: unlockedLevels,
                    selectedLevel: $selectedLevel
                )
            case .game:
                BirdBallView(
                    currentScreen: $currentScreen,
                    highScore: $highScore,
                    unlockedLevels: $unlockedLevels,
                    birdEnergy: $birdEnergy,
                    achievements: $achievements,
                    startingLevel: selectedLevel
                )
            case .levels:
                LevelsView(
                    currentScreen: $currentScreen,
                    unlockedLevels: unlockedLevels,
                    highScore: highScore,
                    selectedLevel: $selectedLevel
                )
            case .upgrades:
                UpgradesView(
                    currentScreen: $currentScreen,
                    birdEnergy: $birdEnergy
                )
            case .achievements:
                AchievementsView(
                    currentScreen: $currentScreen,
                    achievements: achievements
                )
            }
        }
        .onChange(of: highScore) { oldValue,newValue in
            UserDefaults.standard.set(newValue, forKey: "highScore")
        }
        .onChange(of: unlockedLevels) { oldValue,newValue in
            UserDefaults.standard.set(newValue, forKey: "unlockedLevels")
        }
        .onChange(of: birdEnergy) { oldValue,newValue in
            UserDefaults.standard.set(newValue, forKey: "birdEnergy")
        }
        .onAppear {
            // Initialize with level 1 unlocked if not set
            if UserDefaults.standard.integer(forKey: "unlockedLevels") == 0 {
                UserDefaults.standard.set(1, forKey: "unlockedLevels")
                unlockedLevels = 1
            }
            // Initialize selectedLevel to highest unlocked level
            selectedLevel = unlockedLevels
        }
    }
}

// MARK: - Main Menu View
struct MainMenuView: View {
    @Binding var currentScreen: ContentView.GameScreen
    let highScore: Int
    let birdEnergy: Int
    let unlockedLevels: Int
    @Binding var selectedLevel: Int
    
    var body: some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(spacing: 0) {
                    
                    // Stats Section at Top
                    HStack(spacing: 15) {
                        StatBadge(icon: "trophy.fill", value: "\(highScore)", color: .yellow)
                        StatBadge(icon: "bolt.fill", value: "\(birdEnergy)", color: .green)
                        StatBadge(icon: "lock.open.fill", value: "\(unlockedLevels)/5", color: .blue)
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 60)
                    .padding(.bottom, 40)
                    
                    // Bird Ball Button in Center
                    VStack(spacing: 20) {
                        HexagonButton(
                            title: "BIRDBALL BRICKYWALL",
                            subtitle: unlockedLevels > 1 ? "Level \(unlockedLevels)" : "Start Adventure",
                            icon: "play.fill",
                            color: .green,
                            action: {
                                // Start at the highest unlocked level
                                selectedLevel = unlockedLevels
                                currentScreen = .game
                            }
                        )
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 40)
                    
                    // Bottom Row - All Other Buttons
                    VStack(spacing: 20) {
                        HStack(spacing: 20) {
                            DiamondButton(
                                title: "LEVELS",
                                subtitle: "Select Stage",
                                icon: "map.fill",
                                color: .blue,
                                action: { currentScreen = .levels }
                            )
                            
                            DiamondButton(
                                title: "UPGRADES",
                                subtitle: "Power Ups",
                                icon: "hammer.fill",
                                color: .orange,
                                action: { currentScreen = .upgrades }
                            )
                        }
                        
                        HStack(spacing: 20) {
                            CircleButton(
                                title: "ACHIEVEMENTS",
                                subtitle: "Trophies",
                                icon: "star.fill",
                                color: .yellow,
                                action: { currentScreen = .achievements }
                            )
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 50)
                    
                    Spacer(minLength: 50)
                }
                .frame(minHeight: geometry.size.height)
            }
        }
    }
}

// MARK: - PowerUp System
struct PowerUp: Identifiable {
    let id: UUID
    var position: CGPoint
    let type: PowerUpType
    let color: Color
}

enum PowerUpType {
    case timeFreeze, extraBall, slowMotion, speedBoost, StrikerExpand
    
    var icon: String {
        switch self {
        case .timeFreeze: return "clock"
        case .extraBall: return "circle.grid.2x2"
        case .slowMotion: return "tortoise"
        case .speedBoost: return "bolt"
        case .StrikerExpand: return "arrow.left.and.right"
        }
    }
    
    var color: Color {
        switch self {
        case .timeFreeze: return .green
        case .extraBall: return .blue
        case .slowMotion: return .purple
        case .speedBoost: return .yellow
        case .StrikerExpand: return .orange
        }
    }
}

struct PowerUpView: View {
    let powerUp: PowerUp
    
    var body: some View {
        ZStack {
            Circle()
                .fill(powerUp.color)
                .frame(width: 30, height: 30)
            
            Image(systemName: powerUp.type.icon)
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(.white)
        }
        .position(powerUp.position)
        .shadow(color: powerUp.color, radius: 5)
    }
}


// MARK: - IconButton
struct IconButton: View {
    let icon: String
    var title: String? = nil
    let color: Color
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: title == nil ? 18 : 16, weight: .bold))
                
                if let title = title {
                    Text(title)
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .lineLimit(1)
                }
            }
            .foregroundColor(.white)
            .padding(.horizontal, title == nil ? 14 : 16)
            .padding(.vertical, 10)
            .background(color.opacity(0.9))
            .cornerRadius(12)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(color, lineWidth: 2)
            )
            .shadow(color: color.opacity(0.5), radius: 5, x: 0, y: 3)
        }
        .buttonStyle(ScaleButtonStyle())
    }
}

// MARK: - GameStat
struct GameStat: View {
    let icon: String
    let value: String
    let color: Color
    
    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(color)
            
            Text(value)
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .foregroundColor(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color.black.opacity(0.7))
        .cornerRadius(10)
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(color.opacity(0.3), lineWidth: 1)
        )
    }
}

// MARK: - StatBadge
struct StatBadge: View {
    let icon: String
    let value: String
    let color: Color
    
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 20))
                .foregroundColor(color)
            
            Text(value)
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .foregroundColor(.white)
        }
        .frame(maxWidth: .infinity)
        .padding(15)
        .background(Color.black.opacity(0.5))
        .cornerRadius(15)
        .overlay(
            RoundedRectangle(cornerRadius: 15)
                .stroke(color.opacity(0.3), lineWidth: 2)
        )
    }
}

// MARK: - ScaleButtonStyle
struct ScaleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
            .animation(.easeInOut(duration: 0.1), value: configuration.isPressed)
    }
}

// MARK: - HexagonButton
struct HexagonButton: View {
    let title: String
    let subtitle: String
    let icon: String
    let color: Color
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            ZStack {
                HexagonShape()
                    .fill(Color.black.opacity(0.5))
                    .frame(height: 160)
                    .overlay(
                        HexagonShape()
                            .stroke(color.opacity(0.5), lineWidth: 3)
                    )
                
                VStack(spacing: 12) {
                    Image(systemName: icon)
                        .font(.system(size: 28, weight: .bold))
                        .foregroundColor(Color.white)
                        .padding(.top, 20)
                    
                    VStack(spacing: 4) {
                        Text(title)
                            .font(.system(size: 18, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                            .multilineTextAlignment(.center)
                        
                        Text(subtitle)
                            .font(.system(size: 12, weight: .medium, design: .rounded))
                            .foregroundColor(Color.white)
                    }
                    
                    Image(systemName: "arrow.right.circle.fill")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(Color.white)
                        .padding(.bottom, 15)
                }
                .padding(.horizontal, 20)
            }
        }
        .buttonStyle(ScaleButtonStyle())
    }
}

// MARK: - DiamondButton
struct DiamondButton: View {
    let title: String
    let subtitle: String
    let icon: String
    let color: Color
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            ZStack {
                DiamondShape()
                    .fill(Color.black.opacity(0.5))
                    .frame(width: 140, height: 140)
                    .overlay(
                        DiamondShape()
                            .stroke(color.opacity(0.5), lineWidth: 3)
                    )
                
                VStack(spacing: 8) {
                    Image(systemName: icon)
                        .font(.system(size: 24, weight: .bold))
                        .foregroundColor(Color.white)
                        .padding(.top, 10)
                    
                    VStack(spacing: 3) {
                        Text(title)
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                            .multilineTextAlignment(.center)
                        
                        Text(subtitle)
                            .font(.system(size: 10, weight: .medium, design: .rounded))
                            .foregroundColor(Color.orange)
                    }
                    
                    Image(systemName: "chevron.right.circle.fill")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(Color.white)
                        .padding(.bottom, 12)
                }
                .padding(.horizontal, 15)
            }
        }
        .buttonStyle(ScaleButtonStyle())
    }
}

// MARK: - CircleButton
struct CircleButton: View {
    let title: String
    let subtitle: String
    let icon: String
    let color: Color
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .fill(Color.black.opacity(0.5))
                    .frame(width: 120, height: 120)
                    .overlay(
                        Circle()
                            .stroke(color.opacity(0.5), lineWidth: 3)
                    )
                
                VStack(spacing: 6) {
                    Image(systemName: icon)
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(color)
                        .padding(.top, 8)
                    
                    VStack(spacing: 2) {
                        Text(title)
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                            .multilineTextAlignment(.center)
                        
                        Text(subtitle)
                            .font(.system(size: 8, weight: .medium, design: .rounded))
                            .foregroundColor(Color.white)
                    }
                    
                    Image(systemName: "chevron.right.circle.fill")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(Color.white)
                        .padding(.bottom, 10)
                }
                .padding(.horizontal, 10)
            }
        }
        .buttonStyle(ScaleButtonStyle())
    }
}

// MARK: - Shapes
struct HexagonShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let width = rect.width
        let height = rect.height
        
        path.move(to: CGPoint(x: width * 0.25, y: 0))
        path.addLine(to: CGPoint(x: width * 0.75, y: 0))
        path.addLine(to: CGPoint(x: width, y: height * 0.5))
        path.addLine(to: CGPoint(x: width * 0.75, y: height))
        path.addLine(to: CGPoint(x: width * 0.25, y: height))
        path.addLine(to: CGPoint(x: 0, y: height * 0.5))
        path.closeSubpath()
        
        return path
    }
}

struct DiamondShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let width = rect.width
        let height = rect.height
        
        path.move(to: CGPoint(x: center.x, y: center.y - height/2))
        path.addLine(to: CGPoint(x: center.x + width/2, y: center.y))
        path.addLine(to: CGPoint(x: center.x, y: center.y + height/2))
        path.addLine(to: CGPoint(x: center.x - width/2, y: center.y))
        path.closeSubpath()
        
        return path
    }
}

// MARK: - StarView
struct StarView: View {
    @State private var twinkle = false
    @State private var x: CGFloat = CGFloat.random(in: 0...UIScreen.main.bounds.width)
    @State private var y: CGFloat = CGFloat.random(in: 0...UIScreen.main.bounds.height)
    @State private var size: CGFloat = CGFloat.random(in: 1...3)
    @State private var delay: Double = Double.random(in: 0...2)
    
    var body: some View {
        Circle()
            .fill(Color.white)
            .frame(width: size, height: size)
            .position(x: x, y: y)
            .opacity(twinkle ? 1 : 0.3)
            .animation(
                Animation.easeInOut(duration: 1 + delay)
                    .repeatForever(autoreverses: true)
                    .delay(delay),
                value: twinkle
            )
            .onAppear {
                twinkle = true
            }
    }
}

// MARK: - ParticleView
struct ParticleView: View {
    @State private var move = false
    @State private var x: CGFloat = CGFloat.random(in: 0...UIScreen.main.bounds.width)
    @State private var y: CGFloat = CGFloat.random(in: 0...UIScreen.main.bounds.height)
    
    var body: some View {
        Circle()
            .fill(Color.blue.opacity(0.3))
            .frame(width: 2, height: 2)
            .position(x: x, y: y)
            .offset(y: move ? 100 : 0)
            .opacity(move ? 0 : 1)
            .animation(
                Animation.linear(duration: Double.random(in: 3...8))
                    .repeatForever(autoreverses: false)
                    .delay(Double.random(in: 0...5)),
                value: move
            )
            .onAppear {
                move = true
            }
    }
}

// MARK: - LevelsView
struct LevelsView: View {
    @Binding var currentScreen: ContentView.GameScreen
    let unlockedLevels: Int
    let highScore: Int
    @Binding var selectedLevel: Int
    
    let levels = [
        ("Forest Zone", "4 walls • 60s • 40 pts", "1.circle.fill", Color.blue, 40),
        ("Mountain Pass", "8 walls • 75s • 160 pts • Birds", "2.circle.fill", Color.purple, 160),
        ("Sky Kingdom", "15 walls • 90s • 450 pts • Rare Birds", "3.circle.fill", Color.orange, 450),
        ("Cloud Peak", "20 walls • 105s • 800 pts • Exotic Birds", "4.circle.fill", Color.green, 800),
        ("Golden Summit", "25 walls • 120s • 1250 pts • Legendary Birds", "5.circle.fill", Color.red, 1250)
    ]
    
    var body: some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(spacing: 0) {
                    HeaderView(title: "GAME LEVELS", subtitle: "Choose your challenge")
                        .padding(.top, 40)
                        .padding(.bottom, 20)
                    
                    Text("High Score: \(highScore)")
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundColor(.yellow)
                        .padding()
                        .background(Color.black.opacity(0.5))
                        .cornerRadius(15)
                        .padding(.bottom, 30)
                    
                    LazyVGrid(columns: [GridItem(.flexible())], spacing: 16) {
                        ForEach(0..<levels.count, id: \.self) { index in
                            LevelCard(
                                title: levels[index].0,
                                description: levels[index].1,
                                icon: levels[index].2,
                                color: levels[index].3,
                                targetScore: levels[index].4,
                                level: index + 1,
                                isUnlocked: index + 1 <= unlockedLevels,
                                action: {
                                    selectedLevel = index + 1
                                    currentScreen = .game
                                }
                            )
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 30)
                    
                    IconButton(icon: "chevron.left", title: "Back to Menu", color: .gray) {
                        currentScreen = .mainMenu
                    }
                    .padding(.bottom, 50)
                    
                    Spacer(minLength: 50)
                }
                .frame(minHeight: geometry.size.height)
            }
        }
    }
}

// MARK: - LevelCard
struct LevelCard: View {
    let title: String
    let description: String
    let icon: String
    let color: Color
    let targetScore: Int
    let level: Int
    let isUnlocked: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            HStack {
                Image(systemName: icon)
                    .font(.system(size: 30))
                    .foregroundColor(isUnlocked ? color : .gray)
                    .frame(width: 50)
                
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundColor(isUnlocked ? .white : .gray)
                    
                    Text(description)
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundColor(isUnlocked ? .yellow : .gray)
                    
                    Text("Target: \(targetScore) pts")
                        .font(.system(size: 10, weight: .medium, design: .rounded))
                        .foregroundColor(isUnlocked ? .green : .gray)
                }
                
                Spacer()
                
                VStack(spacing: 4) {
                    Image(systemName: isUnlocked ? "lock.open.fill" : "lock.fill")
                        .foregroundColor(isUnlocked ? .green : .red)
                    
                    Text("Level \(level)")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundColor(.cyan)
                }
            }
            .padding()
            .background(isUnlocked ? color.opacity(0.2) : Color.gray.opacity(0.2))
            .cornerRadius(15)
            .overlay(
                RoundedRectangle(cornerRadius: 15)
                    .stroke(isUnlocked ? color : .gray, lineWidth: 2)
            )
        }
        .disabled(!isUnlocked)
        .buttonStyle(ScaleButtonStyle())
    }
}

// MARK: - UpgradesView
struct UpgradesView: View {
    @Binding var currentScreen: ContentView.GameScreen
    @Binding var birdEnergy: Int
    
    let upgrades = [
        UpgradeItem(name: "Slow Motion", description: "Slows ball movement", cost: 100, type: .slowMotion, icon: "tortoise.fill"),
        UpgradeItem(name: "Extra Attempts", description: "Additional Attempts per level", cost: 150, type: .extraBall, icon: "circle.grid.2x2.fill"),
        UpgradeItem(name: "Base Expand", description: "Wider ball Base", cost: 200, type: .StrikerExpand, icon: "arrow.left.and.right.circle.fill"),
        UpgradeItem(name: "Bonus Time", description: "Additional time", cost: 250, type: .timeFreeze, icon: "clock.fill"),
        UpgradeItem(name: "Speed Boost", description: "Increased ball speed", cost: 300, type: .speedBoost, icon: "bolt.fill")
    ]
    
    var body: some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(spacing: 0) {
                    HeaderView(title: "BIRDBALL UPGRADES", subtitle: "Enhance your powers")
                        .padding(.top, 40)
                        .padding(.bottom, 20)
                    
                    Text("Bird Energy: \(birdEnergy)")
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .foregroundColor(.green)
                        .padding()
                        .background(Color.black.opacity(0.5))
                        .cornerRadius(15)
                        .padding(.bottom, 30)
                    
                    LazyVGrid(columns: [GridItem(.flexible())], spacing: 16) {
                        ForEach(upgrades) { upgrade in
                            UpgradeCard(upgrade: upgrade, birdEnergy: birdEnergy) {
                                if birdEnergy >= upgrade.cost {
                                    birdEnergy -= upgrade.cost
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 30)
                    
                    IconButton(icon: "chevron.left", title: "Back to Menu", color: .gray) {
                        currentScreen = .mainMenu
                    }
                    .padding(.bottom, 50)
                    
                    Spacer(minLength: 50)
                }
                .frame(minHeight: geometry.size.height)
            }
        }
    }
}

// MARK: - UpgradeCard
struct UpgradeCard: View {
    let upgrade: UpgradeItem
    let birdEnergy: Int
    let action: () -> Void
    
    var canAfford: Bool {
        birdEnergy >= upgrade.cost
    }
    
    var body: some View {
        HStack {
            Image(systemName: upgrade.icon)
                .font(.system(size: 30))
                .foregroundColor(canAfford ? .blue : .gray)
                .frame(width: 50)
            
            VStack(alignment: .leading, spacing: 4) {
                Text(upgrade.name)
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundColor(canAfford ? .white : .gray)
                
                Text(upgrade.description)
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundColor(canAfford ? .yellow : .gray)
            }
            
            Spacer()
            
            VStack(spacing: 8) {
                Text("\(upgrade.cost) BE")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundColor(canAfford ? .green : .red)
                
                Button("Buy") {
                    action()
                }
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundColor(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(canAfford ? Color.green : Color.gray)
                .cornerRadius(8)
                .disabled(!canAfford)
            }
        }
        .padding()
        .background(Color.black.opacity(0.3))
        .cornerRadius(15)
    }
}



// MARK: - AchievementsView
struct AchievementsView: View {
    @Binding var currentScreen: ContentView.GameScreen
    let achievements: [Achievement]
    
    var body: some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(spacing: 0) {
                    HeaderView(title: "BIRDBALL TROPHIES", subtitle: "Your accomplishments")
                        .padding(.top, 40)
                        .padding(.bottom, 30)
                    
                    if achievements.isEmpty {
                        VStack {
                            Spacer()
                            Text("No achievements yet!\nComplete levels to earn trophies.")
                                .font(.system(size: 18, weight: .medium, design: .rounded))
                                .foregroundColor(.gray)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 20)
                                .padding(.bottom, 30)
                            Spacer()
                        }
                        .frame(height: geometry.size.height * 0.5) // Take substantial vertical space
                    } else {
                        LazyVGrid(columns: [GridItem(.flexible())], spacing: 16) {
                            ForEach(achievements) { achievement in
                                AchievementCard(achievement: achievement)
                            }
                        }
                        .padding(.horizontal, 20)
                        .padding(.bottom, 30)
                    }
                    
                    IconButton(icon: "chevron.left", title: "Back to Menu", color: .gray) {
                        currentScreen = .mainMenu
                    }
                    .padding(.bottom, 50)
                    
                    Spacer(minLength: 50)
                }
                .frame(minHeight: geometry.size.height)
                .frame(width: geometry.size.width) // Ensure full width
            }
        }
    }
}


// MARK: - AchievementCard
struct AchievementCard: View {
    let achievement: Achievement
    
    var body: some View {
        HStack {
            Image(systemName: "trophy.fill")
                .font(.system(size: 30))
                .foregroundColor(.yellow)
                .frame(width: 50)
            
            VStack(alignment: .leading, spacing: 4) {
                Text(achievement.name)
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                
                Text(achievement.formattedDate)
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundColor(.gray)
            }
            
            Spacer()
            
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 24))
                .foregroundColor(.green)
        }
        .padding()
        .background(Color.black.opacity(0.3))
        .cornerRadius(15)
    }
}

// MARK: - HeaderView
struct HeaderView: View {
    let title: String
    let subtitle: String
    
    var body: some View {
        VStack(spacing: 8) {
            Text(title)
                .font(.system(size: 32, weight: .black, design: .rounded))
                .foregroundColor(.white)
                .multilineTextAlignment(.center)
            
            Text(subtitle)
                .font(.system(size: 16, weight: .medium, design: .rounded))
                .foregroundColor(.yellow)
                .multilineTextAlignment(.center)
        }
    }
}

// MARK: - Popup Views
struct LevelCompletePopup: View {
    let level: Int
    let score: Int
    let timeBonus: Int
    let targetScore: Int
    let onContinue: () -> Void
    
    var body: some View {
        ZStack {
            Color.black.opacity(0.8)
                .ignoresSafeArea()
            
            VStack(spacing: 20) {
                Image(systemName: "trophy.fill")
                    .font(.system(size: 60))
                    .foregroundColor(.yellow)
                
                Text("LEVEL \(level) COMPLETE!")
                    .font(.system(size: 28, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                    .multilineTextAlignment(.center)
                
                Text("Congratulations! You've mastered this level.")
                    .font(.system(size: 16, weight: .medium, design: .rounded))
                    .foregroundColor(.green)
                    .multilineTextAlignment(.center)
                
                VStack(spacing: 10) {
                    StatRow(label: "Score", value: "\(score)", color: .yellow)
                    StatRow(label: "Time Bonus", value: "+\(timeBonus)", color: .green)
                    StatRow(label: "Target Score", value: "\(targetScore)", color: .blue)
                    StatRow(label: "Total", value: "\(score + timeBonus)", color: .cyan)
                }
                .padding()
                .background(Color.white.opacity(0.1))
                .cornerRadius(15)
                
                IconButton(icon: "arrow.right.circle.fill", title: level < 5 ? "Next Level" : "Victory!", color: .green) {
                    onContinue()
                }
            }
            .padding(30)
            .background(
                LinearGradient(
                    gradient: Gradient(colors: [.blue.opacity(0.3), .purple.opacity(0.3)]),
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .cornerRadius(25)
            .overlay(
                RoundedRectangle(cornerRadius: 25)
                    .stroke(Color.blue.opacity(0.5), lineWidth: 2)
            )
            .padding(40)
        }
    }
}

struct GameOverPopup: View {
    let score: Int
    let highScore: Int
    let level: Int
    let onRestart: () -> Void
    let onMenu: () -> Void
    
    var body: some View {
        ZStack {
            Color.black.opacity(0.8)
                .ignoresSafeArea()
            
            VStack(spacing: 20) {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 60))
                    .foregroundColor(.red)
                
                Text("GAME OVER")
                    .font(.system(size: 28, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                
                Text("Level \(level) was too challenging...")
                    .font(.system(size: 16, weight: .medium, design: .rounded))
                    .foregroundColor(.orange)
                    .multilineTextAlignment(.center)
                
                VStack(spacing: 10) {
                    StatRow(label: "Final Score", value: "\(score)", color: .yellow)
                    StatRow(label: "High Score", value: "\(highScore)", color: score == highScore ? .green : .orange)
                    StatRow(label: "Level", value: "\(level)", color: .cyan)
                }
                .padding()
                .background(Color.white.opacity(0.1))
                .cornerRadius(15)
                
                VStack(spacing: 12) {
                    IconButton(icon: "arrow.clockwise", title: "Play Again", color: .blue) {
                        onRestart()
                    }
                    
                    IconButton(icon: "house.fill", title: "Main Menu", color: .purple) {
                        onMenu()
                    }
                }
            }
            .padding(30)
            .background(
                LinearGradient(
                    gradient: Gradient(colors: [.red.opacity(0.3), .orange.opacity(0.3)]),
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .cornerRadius(25)
            .overlay(
                RoundedRectangle(cornerRadius: 25)
                    .stroke(Color.red.opacity(0.5), lineWidth: 2)
            )
            .padding(40)
        }
    }
}

struct PauseMenu: View {
    let onResume: () -> Void
    let onRestart: () -> Void
    let onMenu: () -> Void
    
    var body: some View {
        ZStack {
            Color.black.opacity(0.8)
                .ignoresSafeArea()
            
            VStack(spacing: 20) {
                Image(systemName: "pause.circle.fill")
                    .font(.system(size: 60))
                    .foregroundColor(.blue)
                
                Text("GAME PAUSED")
                    .font(.system(size: 28, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                
                VStack(spacing: 12) {
                    IconButton(icon: "play.fill", title: "Resume", color: .green) {
                        onResume()
                    }
                    
                    IconButton(icon: "arrow.clockwise", title: "Restart", color: .orange) {
                        onRestart()
                    }
                    
                    IconButton(icon: "house.fill", title: "Main Menu", color: .purple) {
                        onMenu()
                    }
                }
            }
            .padding(30)
            .background(Color.white.opacity(0.1))
            .cornerRadius(25)
            .overlay(
                RoundedRectangle(cornerRadius: 25)
                    .stroke(Color.blue.opacity(0.5), lineWidth: 2)
            )
            .padding(40)
        }
    }
}

// MARK: - StatRow
struct StatRow: View {
    let label: String
    let value: String
    let color: Color
    
    var body: some View {
        HStack {
            Text(label)
                .font(.system(size: 16, weight: .medium, design: .rounded))
                .foregroundColor(.white)
            
            Spacer()
            
            Text(value)
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundColor(color)
        }
    }
}

// MARK: - Data Models
struct UpgradeItem: Identifiable {
    let id = UUID()
    let name: String
    let description: String
    let cost: Int
    let type: PowerUpType
    let icon: String
}

struct Achievement: Identifiable {
    let id = UUID()
    let name: String
    let date: Date
    
    var formattedDate: String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        return formatter.string(from: date)
    }
}

// MARK: - Preview
#Preview {
    ContentView()
}

