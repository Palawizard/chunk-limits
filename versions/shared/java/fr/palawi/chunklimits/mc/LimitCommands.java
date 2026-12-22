package fr.palawi.chunklimits.mc;

import com.mojang.brigadier.CommandDispatcher;
import com.mojang.brigadier.arguments.IntegerArgumentType;
import com.mojang.brigadier.arguments.StringArgumentType;
import com.mojang.brigadier.builder.LiteralArgumentBuilder;
import com.mojang.brigadier.context.CommandContext;
import com.mojang.brigadier.exceptions.CommandSyntaxException;
import fr.palawi.chunklimits.core.ModInfo;
import fr.palawi.chunklimits.core.Permission;
import fr.palawi.chunklimits.core.alert.AlertLine;
import fr.palawi.chunklimits.core.alert.AlertMessages;
import fr.palawi.chunklimits.core.alert.CommandLines;
import fr.palawi.chunklimits.core.count.ChunkCounter;
import fr.palawi.chunklimits.core.count.DimensionCounts;
import fr.palawi.chunklimits.core.count.TopChunks;
import fr.palawi.chunklimits.core.incident.Incident;
import fr.palawi.chunklimits.core.incident.TeleportSpot;
import fr.palawi.chunklimits.core.rules.Rule;
import fr.palawi.chunklimits.mixin.CommandSourceStackAccessor;
import java.util.ArrayList;
import java.util.List;
import net.minecraft.commands.CommandSourceStack;
import net.minecraft.commands.Commands;
import net.minecraft.commands.SharedSuggestionProvider;
import net.minecraft.core.BlockPos;
import net.minecraft.network.chat.Component;
import net.minecraft.server.level.ServerLevel;
import net.minecraft.server.level.ServerPlayer;
import net.minecraft.server.rcon.RconConsoleSource;
import net.minecraft.world.entity.EntityType;
import net.minecraft.world.level.block.state.BlockState;

/**
 * {@code /chunklimits} (CMD-01 to CMD-03). The root answers the mod version to whoever holds one of
 * the command nodes; each subcommand needs its own node (PERM-01): a player is asked through the
 * loader's check, any other source through the node's op level.
 */
public final class LimitCommands {
    private LimitCommands() {}

    public static void register(CommandDispatcher<CommandSourceStack> dispatcher) {
        dispatcher.register(Commands.literal(ModInfo.MOD_ID)
                .requires(LimitCommands::anyCommand)
                .executes(context -> {
                    String line = ModInfo.versionLine(ChunkLimitsMod.version());
                    succeed(context, Component.literal(line));
                    return 1;
                })
                .then(sub("status", Permission.COMMAND_STATUS).executes(LimitCommands::status))
                .then(sub("list", Permission.COMMAND_LIST)
                        .executes(context -> list(context, 1))
                        .then(Commands.argument("page", IntegerArgumentType.integer(1))
                                .executes(context -> list(context, IntegerArgumentType.getInteger(context, "page")))))
                .then(sub("here", Permission.COMMAND_HERE).executes(LimitCommands::here))
                .then(sub("top", Permission.COMMAND_TOP)
                        .executes(context -> top(context, null))
                        .then(Commands.argument("rule", StringArgumentType.word())
                                .suggests((context, builder) -> SharedSuggestionProvider.suggest(ruleNames(), builder))
                                .executes(context -> top(context, StringArgumentType.getString(context, "rule")))))
                .then(sub("tp", Permission.COMMAND_TP)
                        .then(Commands.argument("id", IntegerArgumentType.integer(1))
                                .executes(context -> tp(context, IntegerArgumentType.getInteger(context, "id")))))
                .then(sub("show", Permission.COMMAND_SHOW)
                        .then(Commands.literal("off").executes(LimitCommands::showOff))
                        .then(Commands.argument("id", IntegerArgumentType.integer(1))
                                .executes(context -> show(context, IntegerArgumentType.getInteger(context, "id")))))
                .then(sub("alerts", Permission.COMMAND_ALERTS)
                        .then(Commands.literal("on").executes(context -> alerts(context, true)))
                        .then(Commands.literal("off").executes(context -> alerts(context, false))))
                .then(sub("reload", Permission.COMMAND_RELOAD).executes(LimitCommands::reload)));
    }

    private static LiteralArgumentBuilder<CommandSourceStack> sub(String name, Permission permission) {
        return Commands.literal(name).requires(source -> allowed(source, permission));
    }

    private static boolean allowed(CommandSourceStack source, Permission permission) {
        ServerPlayer player = source.getPlayer();
        if (player != null) {
            return ChunkLimitsMod.permissions().has(player, permission);
        }
        return Game.allowed(source, permission.opLevel());
    }

    private static boolean anyCommand(CommandSourceStack source) {
        for (Permission permission : Permission.values()) {
            if (permission.path().startsWith("command.") && allowed(source, permission)) {
                return true;
            }
        }
        return false;
    }

    private static int status(CommandContext<CommandSourceStack> context) {
        LimitServer state = state(context);
        if (state == null) {
            return 0;
        }
        ChunkCounter<BlockState, EntityType<?>> counter = state.counter();
        send(
                context,
                CommandLines.status(
                        ChunkLimitsMod.version(),
                        state.configError(),
                        state.reloadError(),
                        state.unknownTargets(),
                        counter.rules().size(),
                        state.countedChunks(),
                        counter.incidents().openCount(),
                        counter.incidents().newestFirst().size()));
        return 1;
    }

    private static int list(CommandContext<CommandSourceStack> context, int page) {
        LimitServer state = state(context);
        if (state == null) {
            return 0;
        }
        send(context, CommandLines.list(state.counter().incidents().newestFirst(), page));
        return 1;
    }

    private static int here(CommandContext<CommandSourceStack> context) {
        LimitServer state = state(context);
        if (state == null) {
            return 0;
        }
        ServerLevel level = context.getSource().getLevel();
        DimensionCounts<BlockState, EntityType<?>> dimension = state.dimension(level);
        long chunk = ChunkScan.chunkOf(BlockPos.containing(context.getSource().getPosition()));
        List<AlertMessages.RuleCount> counts = new ArrayList<>();
        List<Rule> rules = state.counter().rules().rules();
        for (int rule = 0; rule < rules.size(); rule++) {
            if (dimension.applies(rule)) {
                counts.add(new AlertMessages.RuleCount(
                        rules.get(rule).name(),
                        dimension.count(chunk, rule),
                        rules.get(rule).limit()));
            }
        }
        send(context, CommandLines.here(dimension.id(), chunk, counts));
        return 1;
    }

    private static int top(CommandContext<CommandSourceStack> context, String ruleName) {
        LimitServer state = state(context);
        if (state == null) {
            return 0;
        }
        ChunkCounter<BlockState, EntityType<?>> counter = state.counter();
        int only = ruleName == null ? -1 : counter.rules().indexOf(ruleName);
        if (ruleName != null && only < 0) {
            fail(context, ChatComponents.of(CommandLines.unknownRule(ruleName)));
            return 0;
        }
        TopChunks top = new TopChunks();
        List<ServerLevel> levels = new ArrayList<>();
        for (ServerLevel level : context.getSource().getServer().getAllLevels()) {
            levels.add(level);
            DimensionCounts<BlockState, EntityType<?>> dimension = state.dimension(level);
            for (int rule = 0; rule < counter.rules().size(); rule++) {
                if ((only < 0 || rule == only) && dimension.applies(rule)) {
                    int index = rule;
                    int limit = counter.rules().get(rule).limit();
                    dimension.forEachCount(rule, (chunk, count) -> {
                        if (dimension.loaded(chunk)) {
                            top.offer(dimension.id(), chunk, index, count, limit);
                        }
                    });
                }
            }
        }
        List<CommandLines.TopLine> lines = new ArrayList<>();
        for (TopChunks.Entry entry : top.top()) {
            lines.add(new CommandLines.TopLine(
                    entry.dimension(),
                    entry.chunk(),
                    counter.rules().get(entry.rule()).name(),
                    entry.count(),
                    entry.limit(),
                    teleportCommand(state, levels, entry)));
        }
        send(context, CommandLines.top(ruleName, lines));
        return 1;
    }

    /**
     * The open incident's {@code tp} when there is one; otherwise the vanilla teleport to the
     * chunk centre, on top of the heightmap, which needs the vanilla tp permission (CMD-02).
     */
    private static String teleportCommand(LimitServer state, List<ServerLevel> levels, TopChunks.Entry entry) {
        Incident incident = state.counter().incidents().openIncident(entry.dimension(), entry.chunk(), entry.rule());
        if (incident != null) {
            return "/" + ModInfo.MOD_ID + " tp " + incident.id();
        }
        TeleportSpot spot = TeleportSpot.chunkCentre(entry.chunk());
        int y = Game.surface(level(levels, entry.dimension()), spot.x(), spot.z());
        return "/execute in " + entry.dimension() + " run tp @s " + spot.x() + " " + y + " " + spot.z();
    }

    private static int tp(CommandContext<CommandSourceStack> context, int id) throws CommandSyntaxException {
        ServerPlayer player = context.getSource().getPlayerOrException();
        LimitServer state = state(context);
        if (state == null) {
            return 0;
        }
        Incident incident = state.counter().incidents().get(id);
        List<ServerLevel> levels = new ArrayList<>();
        context.getSource().getServer().getAllLevels().forEach(levels::add);
        if (incident == null) {
            fail(context, ChatComponents.of(CommandLines.noIncident(id)));
            return 0;
        }
        ServerLevel level = level(levels, incident.dimension());
        if (level == null) {
            fail(context, ChatComponents.of(CommandLines.dimensionNotLoaded(incident)));
            return 0;
        }
        TeleportSpot spot = TeleportSpot.of(incident);
        int y = spot.onSurface() ? Game.surface(level, spot.x(), spot.z()) : spot.y();
        teleport(player, level, spot.x() + 0.5, y, spot.z() + 0.5);
        // Another mod can cancel a change of dimension, and the game does not say so.
        if (player.level() != level) {
            fail(context, ChatComponents.of(CommandLines.notTeleported(incident)));
            return 0;
        }
        send(context, List.of(CommandLines.teleported(incident)));
        return 1;
    }

    /** Moves a player to another place, in any level, keeping where they look. */
    private static void teleport(ServerPlayer player, ServerLevel level, double x, double y, double z) {
        float yaw = player.getYRot();
        float pitch = player.getXRot();
        // A sleeping player would be put back beside the bed on waking up. Waking turns them to it.
        if (player.isSleeping()) {
            player.stopSleepInBed(true, true);
        }
        Game.teleport(player, level, x, y, z, yaw, pitch);
    }

    private static int show(CommandContext<CommandSourceStack> context, int id) throws CommandSyntaxException {
        ServerPlayer player = context.getSource().getPlayerOrException();
        LimitServer state = state(context);
        if (state == null) {
            return 0;
        }
        Incident incident = state.counter().incidents().get(id);
        if (incident == null) {
            fail(context, ChatComponents.of(CommandLines.noIncident(id)));
            return 0;
        }
        Markers.Answer answer = state.markers().show(state, player, incident);
        if (!answer.shown()) {
            fail(context, ChatComponents.of(answer.line()));
            return 0;
        }
        send(context, List.of(answer.line()));
        return 1;
    }

    private static int showOff(CommandContext<CommandSourceStack> context) throws CommandSyntaxException {
        ServerPlayer player = context.getSource().getPlayerOrException();
        LimitServer state = state(context);
        if (state == null) {
            return 0;
        }
        send(context, List.of(state.markers().hide(player)));
        return 1;
    }

    private static int alerts(CommandContext<CommandSourceStack> context, boolean on) throws CommandSyntaxException {
        ServerPlayer player = context.getSource().getPlayerOrException();
        LimitServer state = state(context);
        if (state == null) {
            return 0;
        }
        state.alerts().alerts(player.getUUID(), on);
        send(context, List.of(CommandLines.alerts(on)));
        return 1;
    }

    private static int reload(CommandContext<CommandSourceStack> context) {
        LimitServer before = state(context);
        if (before == null) {
            return 0;
        }
        String error = LimitServer.reload();
        if (error != null) {
            fail(context, ChatComponents.of(CommandLines.reloadFailed(error)));
            return 0;
        }
        LimitServer after = LimitServer.current();
        send(
                context,
                CommandLines.reloaded(
                        after.counter().rules().size(),
                        after.closedByReload(),
                        after.reloadWroteDefaults(),
                        after.unknownTargets()));
        return 1;
    }

    private static List<String> ruleNames() {
        LimitServer state = LimitServer.current();
        List<String> names = new ArrayList<>();
        if (state != null) {
            state.counter().rules().rules().forEach(rule -> names.add(rule.name()));
        }
        return names;
    }

    private static ServerLevel level(List<ServerLevel> levels, String dimension) {
        for (ServerLevel level : levels) {
            if (Ids.dimension(level).equals(dimension)) {
                return level;
            }
        }
        return null;
    }

    private static LimitServer state(CommandContext<CommandSourceStack> context) {
        LimitServer state = LimitServer.current();
        if (state == null) {
            fail(context, Component.literal("Chunk Limits is not running"));
        }
        return state;
    }

    private static void send(CommandContext<CommandSourceStack> context, List<AlertLine> lines) {
        lines.forEach(line -> succeed(context, ChatComponents.of(line)));
    }

    private static void succeed(CommandContext<CommandSourceStack> context, Component line) {
        Component ended = ended(context, line);
        context.getSource().sendSuccess(() -> ended, false);
    }

    private static void fail(CommandContext<CommandSourceStack> context, Component line) {
        context.getSource().sendFailure(ended(context, line));
    }

    /** The game sticks the messages of an RCON answer together; Forge and NeoForge end each with a line break. */
    private static Component ended(CommandContext<CommandSourceStack> context, Component line) {
        boolean stuck = BandInfo.LOADER.equals("fabric")
                && ((CommandSourceStackAccessor) context.getSource()).chunklimits$source() instanceof RconConsoleSource;
        return stuck ? Component.empty().append(line).append("\n") : line;
    }
}
