import java.util.Arrays;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

/**
 * What one protocol version changes for this client: the packet ids, by name (incoming ones, then
 * outgoing ones ending in {@code Out}), and the packet layouts, each named after the first protocol
 * that has it.
 */
record JoinBotProfile(int protocol, Map<String, Integer> ids) {
    /**
     * From 1.21 on, the ids are those of the server's generated packets.json report; before it, the
     * registration order in {@code ConnectionProtocol} and in the {@code *Protocols} classes. A dash is
     * a packet that does not exist.
     */
    private static final String PACKETS = """
            protocol                          763 764 765 766 767 768 769 770 771 772 773 774 775 776 777
            loginDisconnect                     0   0   0   0   0   0   0   0   0   0   0   0   0   0   0
            loginSuccess                        2   2   2   2   2   2   2   2   2   2   2   2   2   2   2
            loginCompression                    3   3   3   3   3   3   3   3   3   3   3   3   3   3   3
            loginCustomQuery                    4   4   4   4   4   4   4   4   4   4   4   4   4   4   4
            loginCookieRequest                  -   -   -   5   5   5   5   5   5   5   5   5   5   5   5
            loginAcknowledged                   -   3   3   3   3   3   3   3   3   3   3   3   3   3   3
            loginCustomQueryAnswer              2   2   2   2   2   2   2   2   2   2   2   2   2   2   2
            loginCookieResponse                 -   -   -   4   4   4   4   4   4   4   4   4   4   4   4
            cfgCookieRequest                    -   -   -   0   0   0   0   0   0   0   0   0   0   0   0
            cfgDisconnect                       -   1   1   2   2   2   2   2   2   2   2   2   2   2   2
            cfgFinish                           -   2   2   3   3   3   3   3   3   3   3   3   3   3   3
            cfgKeepAlive                        -   3   3   4   4   4   4   4   4   4   4   4   4   4   4
            cfgPing                             -   4   4   5   5   5   5   5   5   5   5   5   5   5   5
            cfgSelectKnownPacks                 -   -   -  14  14  14  14  14  14  14  14  14  14  14  15
            cfgCodeOfConduct                    -   -   -   -   -   -   -   -   -   -  19  19  19  19  20
            cfgClientInformationOut             -   0   0   0   0   0   0   0   0   0   0   0   0   0   0
            cfgCookieResponseOut                -   -   -   1   1   1   1   1   1   1   1   1   1   1   1
            cfgFinishOut                        -   2   2   3   3   3   3   3   3   3   3   3   3   3   3
            cfgKeepAliveOut                     -   3   3   4   4   4   4   4   4   4   4   4   4   4   4
            cfgPongOut                          -   4   4   5   5   5   5   5   5   5   5   5   5   5   5
            cfgSelectKnownPacksOut              -   -   -   7   7   7   7   7   7   7   7   7   7   7   7
            cfgAcceptCodeOfConductOut           -   -   -   -   -   -   -   -   -   -   9   9   9   9   9
            playAddEntity                       1   1   1   1   1   1   1   1   1   1   1   1   1   1   1
            playBlockUpdate                    10   9   9   9   9   9   9   8   8   8   8   8   8   8   8
            playChunkBatchFinished              -  12  12  12  12  12  12  11  11  11  11  11  11  11  11
            playContainerSetContent            18  19  19  19  19  19  19  18  18  18  18  18  18  18  18
            playContainerSetSlot               20  21  21  21  21  21  21  20  20  20  20  20  20  20  20
            playDisconnect                     26  27  27  29  29  29  29  28  28  28  32  32  32  32  32
            playKeepAlive                      35  36  36  38  38  39  39  38  38  38  43  43  44  44  45
            playLogin                          40  41  41  43  43  44  44  43  43  43  48  48  49  49  50
            playPing                           50  51  51  53  53  55  55  54  54  54  59  59  61  61  62
            playPlayerPosition                 60  62  62  64  64  66  66  65  65  65  70  70  72  72  73
            playRemoveEntities                 62  64  64  66  66  71  71  70  70  70  75  75  77  77  78
            playSectionBlocksUpdate            67  69  71  73  73  78  78  77  77  77  82  82  84  84  86
            playSetActionBarText               70  72  74  76  76  81  81  80  80  80  85  85  87  87  89
            playSetEntityData                  82  84  86  88  88  93  93  92  92  92  97  97  99  99 101
            playSetPlayerTeam                  90  92  94  96  96 103 103 102 102 102 107 107 109 109 111
            playStartConfiguration              - 101 103 105 105 112 112 111 111 111 116 116 118 118 120
            playSystemChat                    100 103 105 108 108 115 115 114 114 114 119 119 121 121 124
            playAcceptTeleportationOut          0   0   0   0   0   0   0   0   0   0   0   0   0   0   0
            playChatCommandOut                  4   4   4   4   4   5   5   5   6   6   6   6   7   7   7
            playChunkBatchReceivedOut           -   7   7   8   8   9   9   9  10  10  10  10  11  11  11
            playClientInformationOut            8   9   9  10  10  12  12  12  13  13  13  13  14  14  14
            playClientTickEndOut                -   -   -   -   -  11  11  11  12  12  12  12  13  13  13
            playConfigurationAcknowledgedOut    -  11  11  12  12  14  14  14  15  15  15  15  16  16  16
            playInteractOut                    16  18  19  22  22  24  24  24  25  25  25  25  26  26  26
            playKeepAliveOut                   18  20  21  24  24  26  26  26  27  27  27  27  28  28  28
            playMovePlayerPosRotOut            21  23  24  27  27  29  29  29  30  30  30  30  31  31  31
            playPlayerLoadedOut                 -   -   -   -   -   -  42  42  43  43  43  43  44  44  44
            playPongOut                        32  35  36  39  39  41  43  43  44  44  44  44  45  45  45
            playUseItemOnOut                   49  52  53  56  56  58  60  62  63  63  63  63  66  66  66
            """;

    /** The profile of a protocol version, or null for one that is not in the table. */
    static JoinBotProfile of(int protocol) {
        List<String[]> rows =
                PACKETS.lines().map(line -> line.trim().split(" +")).toList();
        int column = Arrays.asList(rows.get(0)).indexOf(String.valueOf(protocol));
        if (column < 0) {
            return null;
        }
        Map<String, Integer> ids = new HashMap<>();
        for (String[] row : rows.subList(1, rows.size())) {
            if (!row[column].equals("-")) {
                ids.put(row[0], Integer.valueOf(row[column]));
            }
        }
        return new JoinBotProfile(protocol, ids);
    }

    int id(String packet) {
        return ids.getOrDefault(packet, -1);
    }

    /** 1.20.2: a configuration phase between login and play, and the player's UUID always sent. */
    boolean configurationPhase() {
        return protocol >= 764;
    }

    /** Before 1.20.2 the NBT of an item has a name at its root. */
    boolean itemNbtHasName() {
        return protocol < 764;
    }

    /** 1.20.3: text components are network NBT, not JSON strings. */
    boolean textIsNbt() {
        return protocol >= 765;
    }

    /** Before 1.20.5 a command always carries its signatures, and an item its NBT. */
    boolean commandHasSignatures() {
        return protocol < 766;
    }

    boolean itemHasNbt() {
        return protocol < 766;
    }

    /** 1.21.2: a teleport starts with its id and carries a speed. */
    boolean teleportIdFirst() {
        return protocol >= 768;
    }

    /** 1.21.2: the client says how many particles it shows. */
    boolean particleStatusInClientInfo() {
        return protocol >= 768;
    }

    /** 1.21.2: a block hit says whether it is on the world border. */
    boolean hitHasWorldBorder() {
        return protocol >= 768;
    }

    /** 26.1: an interaction has no kind any more, attacks have their own packet, and it says where it hit. */
    boolean interactionHasLocation() {
        return protocol >= 775;
    }

    /** 26.3: the client confirms a teleport with its position. */
    boolean teleportAnswerHasPosition() {
        return protocol >= 777;
    }
}
