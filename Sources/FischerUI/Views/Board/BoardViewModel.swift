//
//  BoardViewModel.swift
//  FischerUI
//
//  Created by Omar Megdadi on 11/4/25.
//


import FischerCore
import SwiftUI
import ChessKitEngine

@Observable
@MainActor
class BoardViewModel {
    var orientation: Orientation = .whiteSide
    var draggedPiece: Piece? = nil
    var dragOffset: CGSize = CGSizeZero
    var initialSquare: Square? = nil
    var isDragging: Bool = false
    var finalSquare: Square? = nil {
        didSet {
            if let initialSquare, let finalSquare {
                try? game.execute(move: initialSquare >>> finalSquare)
            }
        }
    }
    var boardTheme: BoardTheme = .take
    var pieceTheme: PieceTheme = .cburnett
    var game = Game()
    var pgnGame: PGNGame = PGNGame.mockFen
    var moveInfoList: [MoveInfo] = []
    var currentNag: NAG?
    var index = 0
    let engine = Engine(type: .stockfish)
    var isEngineActive: Bool = false
    
    var engineText: String? = nil
    
    func didLoad() throws {
        if let fen = pgnGame.fen(), let position = Position(fen: fen) {
            game = try Game(position: position)
        } else {
            game = Game()
        }
        
        moveInfoList = pgnGame.elements
            .map { element in
                let whiteMoveInfo = element.moveInfo(for: .white)
                let blackmoveInfo = element.moveInfo(for: .black)
                return [whiteMoveInfo, blackmoveInfo]
            }
            .flatMap{$0}
            .compactMap{$0}
        
        index = 0
        
        // engine is ready to go!
        guard self.engine.isRunning else { return }

        // stop any current engine processing
//            self.engine.send(command: .stop)

        // set engine position to standard starting chess position
        let fen = self.game.position.fen()
        self.engine.send(command: .position(.fen(fen)))

        // start engine analysis with maximum depth of 15
        self.engine.send(command: .go(depth: 15))
    }
    
    func next() {
        guard moveInfoList.count > index else { return }
        let currentSanMove = moveInfoList[index].sanMove
        guard let move = try? Move(game: game, sanMove: currentSanMove) else {
            return
        }
        print("""
        SAN: \(currentSanMove.description)
        Move: \(move.description)
        """
        )
        
        var promotionKind: Piece.Kind = .queen
        switch currentSanMove {
        case .san(let sanDefaultMove):
            promotionKind = sanDefaultMove.promotionTo?.kind ?? .queen
        case .kingsideCastling, .queensideCastling:
            break
        }
        
        currentNag = moveInfoList[index].nag
        
        try? game.execute(move: move, promotion: promotionKind)
        index += 1
        
        // engine is ready to go!
        guard self.engine.isRunning else { return }

        // stop any current engine processing
//            self.engine.send(command: .stop)

        // set engine position to standard starting chess position
        let fen = self.game.position.fen()
        self.engine.send(command: .position(.fen(fen)))

        // start engine analysis with maximum depth of 15
        self.engine.send(command: .go(depth: 15))
    }
    
    func toggleCPU() {
        guard !isEngineActive else { return }
        let fileURL = Bundle.main.url(forResource: "nn-1111cefa1111", withExtension: "nnue")?.absoluteString ?? ""
        let smallFileURL = Bundle.main.url(forResource: "nn-37f18f62d772", withExtension: "nnue")?.absoluteString ?? ""
        self.engine.send(command: .setoption(id: "EvalFile", value: fileURL))
        self.engine.send(command: .setoption(id: "EvalFileSmall", value: smallFileURL))
        engine.loggingEnabled = true
        // set response handler, called when engine issues responses
        engine.receiveResponse = { response in
            switch response {
                case let .info(info):
                    print(info.score)   // engine evaluation score in centipawns
                    print(info.pv)      // array of move strings representing best line
                
                self.engineText = "[Eval: \(info.score)] \(self.transformPV(info.pv))"
                default:
                    break
                }
        }
        // start listening for engine responses
        engine.start {
            self.isEngineActive = true
        
            print("engine is ready to go!")
            guard self.engine.isRunning else { return }

            // stop any current engine processing
    //            self.engine.send(command: .stop)

            // set engine position to standard starting chess position
            let fen = self.game.position.fen()
            self.engine.send(command: .position(.fen(fen)))

            // start engine analysis with maximum depth of 15
            self.engine.send(command: .go(depth: 15))

        }
        // check that engine is running before sending commands
       
    }
    
    func transformPV(_ pv: [String]?) -> String {
        guard let pv = pv else { return "" }
        guard let result = try? game.sanMoveList(from: pv).map(\.description).joined(separator: " ") else { return "" }
        return result
    }
    
    func moveToIndex(_ selectedIndex: Int) {
        forwardGame()
        moveTo(selectedIndex+1)
    }
    
    func lastMove() {
        for i in index..<moveInfoList.count {
            guard moveInfoList.count > i else { return }
            let currentSanMove = moveInfoList[i].sanMove
            guard let move = try? Move(game: game, sanMove: currentSanMove) else {
                return
            }
            print("""
            SAN: \(currentSanMove.description)
            Move: \(move.description)
            """
            )
            
            currentNag = moveInfoList[i].nag
            try? game.execute(move: move)
        }
        index = game.moveCount
    }
    
    func moveTo(_ selectedIndex: Int) {
        for i in index..<selectedIndex {
            guard moveInfoList.count > i else { return }
            let currentSanMove = moveInfoList[i].sanMove
            guard let move = try? Move(game: game, sanMove: currentSanMove) else {
                return
            }
            print("""
            SAN: \(currentSanMove.description)
            Move: \(move.description)
            """
            )
            
            currentNag = moveInfoList[i].nag
            try? game.execute(move: move)
        }
        index = game.moveCount
    }
    
    func undoMove() {
        guard let move = game.undoMove() else { return }
        print("""
        undo Move: \(move.description)
        """)
        index -= 1
        currentNag = game.moveHistory.count > 0 ? moveInfoList[game.moveHistory.count - 1].nag : nil
    }

    func undoGame() {
        for _ in 0..<game.moveCount {
            let _ = game.undoMove()
        }
        index = 0
        currentNag = nil
    }

    func forwardGame() {
        guard game.moveCount > 0 else { return }
        for _ in 1...game.moveCount {
            let _ = game.undoMove()
        }
        index = 0
        currentNag = nil
    }

    func pieceInfo() -> [SquareInfo] {
        let b: [Square] = Square.allCases
        let c = b.map { square in
            let id = game.token.token[square.rawValue]
            return SquareInfo(id: id, piece: game.board[square], square: square)
        }
        return c
    }
}
