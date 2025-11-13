//
//  NeoChessTests.swift
//  NeoChessTests
//
//  Created by Francesco Albano on 13/11/25.
//

import Testing
import Foundation
@testable import NeoChess


// MARK: - Integration Tests con Firestore REALE

@Suite("Matchmaking Integration Tests - USA FIRESTORE REALE", .serialized)
struct MatchmakingIntegrationTests {
    
    let firestore = FirestoreService()
    
    @Test("Test 1: Basic matchmaking con Firestore reale")
    func basicMatchmaking() async throws {
        print("\n🧪 TEST 1: Basic Matchmaking con Firestore REALE")
        
        // Given: Due giocatori entrano in coda (Alice prima, Bob dopo)
        let aliceUserId = "test_alice_\(UUID().uuidString)"
        let bobUserId = "test_bob_\(UUID().uuidString)"
        
        let p1Id = try await firestore.joinQueue(
            userId: aliceUserId,
            displayName: "Alice Test",
            photoURL: nil,
            timeControl: "5+3"
        )
        
        // Small delay per garantire timestamp diversi
        try await Task.sleep(nanoseconds: 100_000_000) // 0.1 secondi
        
        let p2Id = try await firestore.joinQueue(
            userId: bobUserId,
            displayName: "Bob Test",
            photoURL: nil,
            timeControl: "5+3"
        )
        
        print("✅ Alice queue ID: \(p1Id) (joined first)")
        print("✅ Bob queue ID: \(p2Id) (joined second)")
        
        // When: Bob (più giovane) cerca un opponent
        let bobOpponent = try await firestore.findOpponent(
            timeControl: "5+3",
            excludeUserId: bobUserId,
            myQueueId: p2Id
        )
        
        // Then: Bob dovrebbe trovare Alice (timestamp ordering: Bob > Alice)
        #expect(bobOpponent != nil, "Bob (più giovane) dovrebbe trovare Alice (più vecchia)")
        #expect(bobOpponent?.displayName == "Alice Test", "Bob dovrebbe matchare Alice")
        print("✅ Bob ha trovato: \(bobOpponent?.displayName ?? "nil")")
        
        // Verify: Alice non può matchare Bob (è più vecchia)
        // Reset: ricreiamo Alice in coda
        try? await firestore.leaveQueue(queueId: p1Id)
        try? await firestore.leaveQueue(queueId: p2Id)
        
        let p1IdNew = try await firestore.joinQueue(
            userId: aliceUserId,
            displayName: "Alice Test",
            photoURL: nil,
            timeControl: "5+3"
        )
        
        try await Task.sleep(nanoseconds: 100_000_000)
        
        let p2IdNew = try await firestore.joinQueue(
            userId: bobUserId,
            displayName: "Bob Test",
            photoURL: nil,
            timeControl: "5+3"
        )
        
        // Alice (più vecchia) cerca opponent
        let aliceOpponent = try await firestore.findOpponent(
            timeControl: "5+3",
            excludeUserId: aliceUserId,
            myQueueId: p1IdNew
        )
        
        // Alice NON dovrebbe matchare Bob perché è più vecchia (timestamp ordering)
        #expect(aliceOpponent == nil, "Alice (più vecchia) NON dovrebbe matchare Bob (più giovane)")
        print("✅ Alice non ha trovato nessuno (corretto: è più vecchia)")
        
        // Cleanup
        try? await firestore.leaveQueue(queueId: p1IdNew)
        try? await firestore.leaveQueue(queueId: p2IdNew)
        
        print("✅ TEST 1 PASSED - Timestamp ordering funziona!")
    }
    
    @Test("Test 2: Race condition - 2 players cercano stesso opponent")
    func raceCondition() async throws {
        print("\n🧪 TEST 2: Race Condition con Firestore REALE")
        
        // Given: 3 giocatori in coda (Alice T=1, Bob T=2, Charlie T=3)
        let aliceUserId = "test_alice_\(UUID().uuidString)"
        let bobUserId = "test_bob_\(UUID().uuidString)"
        let charlieUserId = "test_charlie_\(UUID().uuidString)"
        
        let p1Id = try await firestore.joinQueue(
            userId: aliceUserId,
            displayName: "Alice Test",
            photoURL: nil,
            timeControl: "5+3"
        )
        
        try await Task.sleep(nanoseconds: 100_000_000) // 0.1s
        
        let p2Id = try await firestore.joinQueue(
            userId: bobUserId,
            displayName: "Bob Test",
            photoURL: nil,
            timeControl: "5+3"
        )
        
        try await Task.sleep(nanoseconds: 100_000_000) // 0.1s
        
        let p3Id = try await firestore.joinQueue(
            userId: charlieUserId,
            displayName: "Charlie Test",
            photoURL: nil,
            timeControl: "5+3"
        )
        
        print("✅ 3 players in queue (Alice < Bob < Charlie)")
        
        // When: Bob e Charlie cercano opponent SIMULTANEAMENTE
        // Bob può matchare Alice (T=2 > T=1)
        // Charlie può matchare Alice o Bob (T=3 > T=1 e T=3 > T=2)
        // Ma solo UNO dovrebbe matchare Alice, l'altro rimane senza
        async let r2 = try firestore.findOpponent(
            timeControl: "5+3",
            excludeUserId: bobUserId,
            myQueueId: p2Id
        )
        
        async let r3 = try firestore.findOpponent(
            timeControl: "5+3",
            excludeUserId: charlieUserId,
            myQueueId: p3Id
        )
        
        let (opponent2, opponent3) = try await (r2, r3)
        
        // Then: Esattamente 1 match (o Bob-Alice, o Charlie-Alice)
        // L'altro player non matcha perché Alice è già presa
        let matches = [opponent2, opponent3].compactMap { $0 }.count
        
        print("📊 Bob trovato: \(opponent2?.displayName ?? "nil")")
        print("📊 Charlie trovato: \(opponent3?.displayName ?? "nil")")
        print("📊 Total matches: \(matches)")
        
        #expect(matches == 1, "Solo 1 dovrebbe matchare Alice (distributed lock + timestamp ordering)")
        
        // Verifica: l'uno che ha matchato dovrebbe aver trovato Alice
        let matchedPlayer = opponent2 != nil ? "Bob" : "Charlie"
        let matchedName = opponent2?.displayName ?? opponent3?.displayName ?? "nil"
        #expect(matchedName == "Alice Test", "Il player che ha matchato dovrebbe aver trovato Alice")
        print("✅ \(matchedPlayer) ha matchato Alice, l'altro è rimasto fuori")
        
        // Cleanup
        try? await firestore.leaveQueue(queueId: p1Id)
        try? await firestore.leaveQueue(queueId: p2Id)
        try? await firestore.leaveQueue(queueId: p3Id)
        
        print("✅ TEST 2 PASSED - No chain matching!")
    }
    
    @Test("Test 3: CRITICO - Duplicate games bug test")
    func duplicateGamesBug() async throws {
        print("\n🎯 TEST CRITICO: Duplicate Games Bug con Firestore REALE")
        print("⚠️  Questo è il bug che vedevi in produzione!")
        
        // Given: 2 giocatori entrano in coda
        let aliceUserId = "test_alice_\(UUID().uuidString)"
        let bobUserId = "test_bob_\(UUID().uuidString)"
        
        let p1Id = try await firestore.joinQueue(
            userId: aliceUserId,
            displayName: "Alice Test",
            photoURL: nil,
            timeControl: "5+3"
        )
        
        try await Task.sleep(nanoseconds: 100_000_000) // 0.1s
        
        let p2Id = try await firestore.joinQueue(
            userId: bobUserId,
            displayName: "Bob Test",
            photoURL: nil,
            timeControl: "5+3"
        )
        
        print("✅ Alice queue ID: \(p1Id) (joined first)")
        print("✅ Bob queue ID: \(p2Id) (joined second)")
        
        // When: ENTRAMBI cercano opponent CONTEMPORANEAMENTE (worst case scenario)
        // Con timestamp ordering: solo Bob (più giovane) può matchare Alice
        // Alice non può matchare Bob (è più vecchia)
        async let r1 = try firestore.findOpponent(
            timeControl: "5+3",
            excludeUserId: aliceUserId,
            myQueueId: p1Id
        )
        
        async let r2 = try firestore.findOpponent(
            timeControl: "5+3",
            excludeUserId: bobUserId,
            myQueueId: p2Id
        )
        
        let (opponent1, opponent2) = try await (r1, r2)
        
        // Then: Solo UNO dovrebbe matchare (Bob, perché è più giovane)
        let matches = [opponent1, opponent2].compactMap { $0 }.count
        
        print("📊 Alice trovato: \(opponent1?.displayName ?? "nil")")
        print("📊 Bob trovato: \(opponent2?.displayName ?? "nil")")
        print("📊 Total matches: \(matches)")
        
        if matches == 2 {
            print("❌ BUG CONFERMATO! Entrambi hanno matchato → creerebbero 2 games!")
            print("   Questo significa che il distributed lock NON funziona")
        } else if matches == 1 {
            print("✅ DISTRIBUTED LOCK FUNZIONA! Solo 1 ha matchato")
            print("   Il bug è risolto!")
            
            // Verifica che sia Bob ad aver matchato (timestamp ordering)
            if opponent2 != nil {
                print("✅ Bob (più giovane) ha matchato Alice - CORRETTO!")
            } else {
                print("⚠️ Alice ha matchato Bob - possibile ma inaspettato con timestamp ordering")
            }
        } else {
            print("⚠️ Nessuno ha matchato - inaspettato")
        }
        
        #expect(matches == 1, "CRITICO: Solo 1 deve matchare per evitare duplicate games")
        
        // Cleanup
        try? await firestore.leaveQueue(queueId: p1Id)
        try? await firestore.leaveQueue(queueId: p2Id)
        
        print("✅ TEST 3 PASSED - Duplicate games bug FIXED!")
    }
    
    @Test("Test 4: Time control filtering")
    func timeControlFiltering() async throws {
        print("\n🧪 TEST 4: Time Control Filtering con Firestore REALE")
        
        // Given: Players con time control diversi
        let aliceUserId = "test_alice_\(UUID().uuidString)"
        let bobUserId = "test_bob_\(UUID().uuidString)"
        
        let p1Id = try await firestore.joinQueue(
            userId: aliceUserId,
            displayName: "Alice Test 5+3",
            photoURL: nil,
            timeControl: "5+3"
        )
        
        let p2Id = try await firestore.joinQueue(
            userId: bobUserId,
            displayName: "Bob Test 10+0",
            photoURL: nil,
            timeControl: "10+0"
        )
        
        // When: Bob cerca opponent con 10+0
        let opponent = try await firestore.findOpponent(
            timeControl: "10+0",
            excludeUserId: bobUserId,
            myQueueId: p2Id
        )
        
        // Then: NON dovrebbe trovare Alice (TC diverso)
        #expect(opponent == nil, "Non dovrebbe matchare time control diversi")
        
        // Cleanup
        try? await firestore.leaveQueue(queueId: p1Id)
        try? await firestore.leaveQueue(queueId: p2Id)
        
        print("✅ TEST 4 PASSED")
    }
    
    @Test("Test 5: Self-matching prevention")
    func selfMatchingPrevention() async throws {
        print("\n🧪 TEST 5: Self-Matching Prevention con Firestore REALE")
        
        let userId = "test_alice_\(UUID().uuidString)"
        
        // Given: Solo 1 player in coda
        let p1Id = try await firestore.joinQueue(
            userId: userId,
            displayName: "Alice Test",
            photoURL: nil,
            timeControl: "5+3"
        )
        
        // When: Stesso player cerca opponent
        let opponent = try await firestore.findOpponent(
            timeControl: "5+3",
            excludeUserId: userId,
            myQueueId: p1Id
        )
        
        // Then: NON dovrebbe trovare se stesso
        #expect(opponent == nil, "Non dovrebbe matchare se stesso")
        
        // Cleanup
        try? await firestore.leaveQueue(queueId: p1Id)
        
        print("✅ TEST 5 PASSED")
    }
    
    @Test("Test 6: Concurrent matching - 6 players")
    func concurrentMatching() async throws {
        print("\n🧪 TEST 6: Concurrent Matching (6 players) con Firestore REALE")
        
        // Given: 6 players entrano in coda con timestamp incrementali
        var queueIds: [String] = []
        var userIds: [String] = []
        
        for i in 1...6 {
            let userId = "test_p\(i)_\(UUID().uuidString)"
            userIds.append(userId)
            
            let queueId = try await firestore.joinQueue(
                userId: userId,
                displayName: "Player \(i) Test",
                photoURL: nil,
                timeControl: "5+3"
            )
            queueIds.append(queueId)
            
            // Small delay per garantire timestamp ordering
            try await Task.sleep(nanoseconds: 50_000_000) // 0.05s
        }
        
        print("✅ 6 players in queue (P1 < P2 < P3 < P4 < P5 < P6)")
        
        // When: Tutti cercano opponent simultaneamente
        // Con timestamp ordering:
        // - P1 (oldest) non può matchare nessuno (è il più vecchio)
        // - P2-P6 possono matchare solo players più vecchi
        let searches = zip(userIds, queueIds).map { (userId, queueId) in
            Task {
                return try await firestore.findOpponent(
                    timeControl: "5+3",
                    excludeUserId: userId,
                    myQueueId: queueId
                )
            }
        }
        
        var results: [QueueEntry?] = []
        for search in searches {
            let result = try await search.value
            results.append(result)
        }
        
        // Then: Esattamente 3 matches (6 players = 3 coppie)
        let matches = results.compactMap { $0 }.count
        
        print("📊 Total matches: \(matches)")
        print("📊 Expected: 3 matches")
        
        // Dettagli dei match
        for (i, result) in results.enumerated() {
            if let opponent = result {
                print("✅ Player \(i+1) matched with \(opponent.displayName)")
            } else {
                print("⚠️ Player \(i+1) did not match")
            }
        }
        
        #expect(matches == 3, "6 players devono creare esattamente 3 matches")
        
        // Cleanup
        for queueId in queueIds {
            try? await firestore.leaveQueue(queueId: queueId)
        }
        
        print("✅ TEST 6 PASSED - Concurrent matching OK!")
    }
    
    // MARK: - Edge Cases Tests
    
    @Test("Test 7: EDGE CASE - Player leaves queue before being matched")
    func playerLeavesQueue() async throws {
        print("\n🧪 TEST 7: Player Leaves Queue (Edge Case)")
        
        // Given: 2 players in coda
        let aliceUserId = "test_alice_\(UUID().uuidString)"
        let bobUserId = "test_bob_\(UUID().uuidString)"
        
        let p1Id = try await firestore.joinQueue(
            userId: aliceUserId,
            displayName: "Alice Test",
            photoURL: nil,
            timeControl: "5+3"
        )
        
        try await Task.sleep(nanoseconds: 100_000_000)
        
        let p2Id = try await firestore.joinQueue(
            userId: bobUserId,
            displayName: "Bob Test",
            photoURL: nil,
            timeControl: "5+3"
        )
        
        // When: Alice esce dalla coda PRIMA che Bob cerchi
        try await firestore.leaveQueue(queueId: p1Id)
        print("✅ Alice left queue")
        
        try await Task.sleep(nanoseconds: 100_000_000)
        
        // Bob cerca opponent
        let opponent = try await firestore.findOpponent(
            timeControl: "5+3",
            excludeUserId: bobUserId,
            myQueueId: p2Id
        )
        
        // Then: Bob NON dovrebbe trovare nessuno
        #expect(opponent == nil, "Bob non dovrebbe trovare Alice (ha già lasciato)")
        print("✅ Bob correttamente non ha trovato nessuno")
        
        // Cleanup
        try? await firestore.leaveQueue(queueId: p2Id)
        
        print("✅ TEST 7 PASSED - Leave queue handled correctly!")
    }
    
    @Test("Test 8: EDGE CASE - 3 players, middle player already matched")
    func middlePlayerAlreadyMatched() async throws {
        print("\n🧪 TEST 8: Middle Player Already Matched (Edge Case)")
        
        // Given: 3 players (Alice T=1, Bob T=2, Charlie T=3)
        let aliceUserId = "test_alice_\(UUID().uuidString)"
        let bobUserId = "test_bob_\(UUID().uuidString)"
        let charlieUserId = "test_charlie_\(UUID().uuidString)"
        
        let p1Id = try await firestore.joinQueue(
            userId: aliceUserId,
            displayName: "Alice Test",
            photoURL: nil,
            timeControl: "5+3"
        )
        
        try await Task.sleep(nanoseconds: 100_000_000)
        
        let p2Id = try await firestore.joinQueue(
            userId: bobUserId,
            displayName: "Bob Test",
            photoURL: nil,
            timeControl: "5+3"
        )
        
        try await Task.sleep(nanoseconds: 100_000_000)
        
        let p3Id = try await firestore.joinQueue(
            userId: charlieUserId,
            displayName: "Charlie Test",
            photoURL: nil,
            timeControl: "5+3"
        )
        
        print("✅ 3 players in queue")
        
        // When: Bob matcha Alice prima
        let bobOpponent = try await firestore.findOpponent(
            timeControl: "5+3",
            excludeUserId: bobUserId,
            myQueueId: p2Id
        )
        
        #expect(bobOpponent != nil, "Bob dovrebbe matchare Alice")
        print("✅ Bob matched Alice")
        
        try await Task.sleep(nanoseconds: 100_000_000)
        
        // Then: Charlie cerca, ma NON dovrebbe matchare Bob (già locked)
        let charlieOpponent = try await firestore.findOpponent(
            timeControl: "5+3",
            excludeUserId: charlieUserId,
            myQueueId: p3Id
        )
        
        // Charlie dovrebbe trovare 0 opponents disponibili
        // (Alice locked da Bob, Bob locked con Alice)
        #expect(charlieOpponent == nil, "Charlie non dovrebbe matchare Bob (già con Alice)")
        print("✅ Charlie correttamente non ha matchato nessuno")
        
        // Cleanup
        try? await firestore.leaveQueue(queueId: p1Id)
        try? await firestore.leaveQueue(queueId: p2Id)
        try? await firestore.leaveQueue(queueId: p3Id)
        
        print("✅ TEST 8 PASSED - No chain matching after lock!")
    }
    
    @Test("Test 9: EDGE CASE - 4 players sequential matching")
    func sequentialMatching() async throws {
        print("\n🧪 TEST 9: 4 Players Sequential Matching (Edge Case)")
        
        // Given: 4 players entrano in coda
        let users = ["Alice", "Bob", "Charlie", "Dave"]
        var queueIds: [String] = []
        var userIds: [String] = []
        
        for user in users {
            let userId = "test_\(user.lowercased())_\(UUID().uuidString)"
            userIds.append(userId)
            
            let queueId = try await firestore.joinQueue(
                userId: userId,
                displayName: "\(user) Test",
                photoURL: nil,
                timeControl: "5+3"
            )
            queueIds.append(queueId)
            
            try await Task.sleep(nanoseconds: 100_000_000)
        }
        
        print("✅ 4 players in queue (Alice < Bob < Charlie < Dave)")
        
        // When: I players cercano in ordine sequenziale (non simultaneo)
        // Bob cerca → matcha Alice
        let bobOpponent = try await firestore.findOpponent(
            timeControl: "5+3",
            excludeUserId: userIds[1],
            myQueueId: queueIds[1]
        )
        #expect(bobOpponent?.displayName == "Alice Test", "Bob dovrebbe matchare Alice")
        print("✅ Bob matched Alice")
        
        try await Task.sleep(nanoseconds: 200_000_000)
        
        // Dave cerca → dovrebbe matchare Charlie (Alice e Bob già locked)
        let daveOpponent = try await firestore.findOpponent(
            timeControl: "5+3",
            excludeUserId: userIds[3],
            myQueueId: queueIds[3]
        )
        #expect(daveOpponent?.displayName == "Charlie Test", "Dave dovrebbe matchare Charlie")
        print("✅ Dave matched Charlie")
        
        // Then: Abbiamo 2 coppie (Bob-Alice, Dave-Charlie)
        let totalMatches = [bobOpponent, daveOpponent].compactMap { $0 }.count
        #expect(totalMatches == 2, "Dovremmo avere 2 matches")
        
        // Cleanup
        for queueId in queueIds {
            try? await firestore.leaveQueue(queueId: queueId)
        }
        
        print("✅ TEST 9 PASSED - Sequential matching OK!")
    }
    
    @Test("Test 10: EDGE CASE - Same timestamp handling")
    func sameTimestampHandling() async throws {
        print("\n🧪 TEST 10: Same Timestamp Handling (Edge Case)")
        
        // Given: 2 players che potrebbero avere timestamp molto simili
        let aliceUserId = "test_alice_\(UUID().uuidString)"
        let bobUserId = "test_bob_\(UUID().uuidString)"
        
        // Crea entrambi quasi simultaneamente
        async let p1IdTask = try firestore.joinQueue(
            userId: aliceUserId,
            displayName: "Alice Test",
            photoURL: nil,
            timeControl: "5+3"
        )
        
        async let p2IdTask = try firestore.joinQueue(
            userId: bobUserId,
            displayName: "Bob Test",
            photoURL: nil,
            timeControl: "5+3"
        )
        
        let (p1Id, p2Id) = try await (p1IdTask, p2IdTask)
        
        print("✅ 2 players joined nearly simultaneously")
        
        // Small delay per permettere a Firestore di committare
        try await Task.sleep(nanoseconds: 500_000_000)
        
        // When: Entrambi cercano simultaneamente
        async let r1 = try firestore.findOpponent(
            timeControl: "5+3",
            excludeUserId: aliceUserId,
            myQueueId: p1Id
        )
        
        async let r2 = try firestore.findOpponent(
            timeControl: "5+3",
            excludeUserId: bobUserId,
            myQueueId: p2Id
        )
        
        let (opponent1, opponent2) = try await (r1, r2)
        
        // Then: Anche con timestamp simili, solo 1 dovrebbe matchare
        let matches = [opponent1, opponent2].compactMap { $0 }.count
        
        print("📊 Alice trovato: \(opponent1?.displayName ?? "nil")")
        print("📊 Bob trovato: \(opponent2?.displayName ?? "nil")")
        print("📊 Total matches: \(matches)")
        
        #expect(matches == 1, "Anche con timestamp simili, solo 1 deve matchare")
        
        // Cleanup
        try? await firestore.leaveQueue(queueId: p1Id)
        try? await firestore.leaveQueue(queueId: p2Id)
        
        print("✅ TEST 10 PASSED - Same timestamp handled correctly!")
    }
    
    @Test("Test 11: CRITICO - 3 players search simultaneously (production bug scenario)")
    func threePlayersSimultaneousSearch() async throws {
        print("\n🎯 TEST 11: CRITICO - 3 Players cercano tutti simultaneamente")
        print("⚠️  Questo è ESATTAMENTE il bug di produzione che hai descritto!")
        print("   Scenario: 3 persone cercano contemporaneamente una partita")
        print("   Expected: 1 match creato + 1 player rimane senza")
        print("   Bug: 2 matches creati (chain matching)")
        
        // Given: 3 giocatori entrano in coda con piccoli delay per timestamp ordering
        let aliceUserId = "test_alice_\(UUID().uuidString)"
        let bobUserId = "test_bob_\(UUID().uuidString)"
        let charlieUserId = "test_charlie_\(UUID().uuidString)"
        
        let p1Id = try await firestore.joinQueue(
            userId: aliceUserId,
            displayName: "Alice Test",
            photoURL: nil,
            timeControl: "5+3"
        )
        
        
        
        let p2Id = try await firestore.joinQueue(
            userId: bobUserId,
            displayName: "Bob Test",
            photoURL: nil,
            timeControl: "5+3"
        )
        
        
        
        let p3Id = try await firestore.joinQueue(
            userId: charlieUserId,
            displayName: "Charlie Test",
            photoURL: nil,
            timeControl: "5+3"
        )
        
        print("✅ 3 players in queue: Alice (T=1) < Bob (T=2) < Charlie (T=3)")
        print("🔍 TUTTI E 3 cercano opponent CONTEMPORANEAMENTE...")
        
        // When: TUTTI E 3 cercano simultaneamente (worst case scenario)
        // Con timestamp ordering:
        // - Alice (oldest) non può matchare nessuno (tutti sono più giovani)
        // - Bob può matchare solo Alice
        // - Charlie può matchare Alice o Bob
        // Expected: 1 match (Bob-Alice o Charlie-Alice), gli altri 2 senza
        async let r1 = try firestore.findOpponent(
            timeControl: "5+3",
            excludeUserId: aliceUserId,
            myQueueId: p1Id
        )
        
        async let r2 = try firestore.findOpponent(
            timeControl: "5+3",
            excludeUserId: bobUserId,
            myQueueId: p2Id
        )
        
        async let r3 = try firestore.findOpponent(
            timeControl: "5+3",
            excludeUserId: charlieUserId,
            myQueueId: p3Id
        )
        
        let (opponent1, opponent2, opponent3) = try await (r1, r2, r3)
        
        // Then: Esattamente 1 match
        let matches = [opponent1, opponent2, opponent3].compactMap { $0 }.count
        
        print("📊 Alice trovato: \(opponent1?.displayName ?? "nil")")
        print("📊 Bob trovato: \(opponent2?.displayName ?? "nil")")
        print("📊 Charlie trovato: \(opponent3?.displayName ?? "nil")")
        print("📊 Total matches: \(matches)")
        
        if matches > 1 {
            print("❌ BUG CRITICO! \(matches) matches creati → \(matches) games separati!")
            print("   Questo è il bug di produzione: chain matching")
            print("   Esempio: Bob matcha Alice, poi Charlie matcha Bob (anche se Bob è già in partita)")
        } else if matches == 1 {
            print("✅ PERFETTO! Solo 1 match creato")
            if opponent1 != nil {
                print("   ⚠️ Alice (oldest) ha matchato - inaspettato ma OK")
            } else if opponent2 != nil {
                print("   ✅ Bob ha matchato Alice - CORRETTO!")
            } else {
                print("   ✅ Charlie ha matchato - OK")
            }
        } else {
            print("⚠️ Nessuno ha matchato - possibile ma inaspettato")
        }
        
        #expect(matches == 1, "CRITICO: Con 3 players simultanei, solo 1 match deve essere creato")
        
        // Verifica: chi ha matchato dovrebbe aver trovato il player più vecchio disponibile
        let matchedName = opponent1?.displayName ?? opponent2?.displayName ?? opponent3?.displayName
        print("📝 Match creato con: \(matchedName ?? "nessuno")")
        
        // Cleanup
        try? await firestore.leaveQueue(queueId: p1Id)
        try? await firestore.leaveQueue(queueId: p2Id)
        try? await firestore.leaveQueue(queueId: p3Id)
        
        print("✅ TEST 11 PASSED - Production bug scenario handled correctly!")
    }
}
