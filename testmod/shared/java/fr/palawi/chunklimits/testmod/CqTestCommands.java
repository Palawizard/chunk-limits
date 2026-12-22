package fr.palawi.chunklimits.testmod;

import com.mojang.brigadier.CommandDispatcher;
import com.mojang.brigadier.arguments.StringArgumentType;
import com.mojang.brigadier.builder.LiteralArgumentBuilder;
import com.mojang.brigadier.context.CommandContext;
import com.mojang.brigadier.exceptions.CommandSyntaxException;
import java.lang.reflect.Method;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;
import java.util.Map;
import java.util.TreeMap;
import java.util.function.Function;
import java.util.stream.Stream;
import net.minecraft.commands.CommandSourceStack;
import net.minecraft.commands.Commands;
import net.minecraft.commands.arguments.EntityArgument;
import net.minecraft.commands.arguments.ResourceLocationArgument;
import net.minecraft.commands.arguments.coordinates.BlockPosArgument;
import net.minecraft.core.BlockPos;
import net.minecraft.core.Direction;
import net.minecraft.core.Registry;
import net.minecraft.core.registries.BuiltInRegistries;
import net.minecraft.network.chat.Component;
import net.minecraft.resources.ResourceLocation;
import net.minecraft.server.level.ServerLevel;
import net.minecraft.server.level.ServerPlayer;
import net.minecraft.server.players.PlayerList;
import net.minecraft.world.InteractionHand;
import net.minecraft.world.InteractionResult;
import net.minecraft.world.entity.Entity;
import net.minecraft.world.entity.EntityType;
import net.minecraft.world.entity.animal.horse.TraderLlama;
import net.minecraft.world.entity.decoration.ItemFrame;
import net.minecraft.world.entity.item.ItemEntity;
import net.minecraft.world.entity.monster.Pillager;
import net.minecraft.world.entity.npc.WanderingTrader;
import net.minecraft.world.entity.npc.WanderingTraderSpawner;
import net.minecraft.world.item.ItemStack;
import net.minecraft.world.item.Items;
import net.minecraft.world.item.MapItem;
import net.minecraft.world.item.context.UseOnContext;
import net.minecraft.world.level.block.Block;
import net.minecraft.world.level.block.state.BlockState;
import net.minecraft.world.level.entity.EntityTypeTest;
import net.minecraft.world.level.levelgen.structure.BoundingBox;
import net.minecraft.world.level.saveddata.maps.MapItemSavedData;
import net.minecraft.world.phys.AABB;
import net.minecraft.world.phys.BlockHitResult;
import net.minecraft.world.phys.Vec3;

/**
 * Dev-only helpers for the smoke test, as the {@code /cqtest} command:
 *
 * <ul>
 *   <li>{@code id entity|item|block <id>} answers the protocol id the join bot logs for that entity
 *       type, item or block (its default state);
 *   <li>{@code actionbar <player> <text>} sends the text to that player's action bar as a mod does,
 *       through the overlay flag of a system message;
 *   <li>{@code items <from> <to>} answers the total count of each item lying on the ground in the
 *       box, by item id;
 *   <li>{@code fakeplace <pos>} has a fake player place a hopper on top of the block at that
 *       position, as a machine of another mod does, and answers the result;
 *   <li>{@code trader} has the game's wandering trader spawner bring a trader with its llamas near
 *       a player, trying until its one in ten roll passes, and answers whether the trader is in the
 *       level, its llamas around it, how many of them it leads and the leads lying on the ground;
 *   <li>{@code framemap <frame>} puts a new map of the place in that item frame, and {@code mapmarkers}
 *       answers how many markers all these maps show, which is one for each still in its frame;
 *   <li>{@code raid <pos>} has a pillager join a raid at that position as the waves do, on a later
 *       task of the server: what a command adds is always let through;
 *   <li>{@code blocktick <pos>} gives the block its scheduled tick, on a later task as well;
 *   <li>{@code randomticks <pos>} gives the block random ticks until it changes, on a later task too;
 *   <li>{@code asfake <command>} runs a command as a fake player without op, and answers its result or
 *       that the player may not run it; {@code asfakeop <command>} makes the player an operator for
 *       the time of the command.
 * </ul>
 *
 * <p>An item named {@value #THROWING_ITEM} throws as it is dropped, as the loot of a broken modded
 * block or mob can. An entity with the tag {@value #STAYING_TAG} cannot change dimension, as when a
 * protection mod forbids it, nor be teleported inside one where the loader asks about that too.
 *
 * <p>Shared by the test mods of every band; each one registers the commands, passes the entities that
 * join a level and asks whether an entity stays in its dimension, with its loader's events.
 */
public final class CqTestCommands {
    /** Turtle eggs crack on one random tick in 500 out of their hours. */
    private static final int MAX_RANDOM_TICKS = 20_000;

    private static final String THROWING_ITEM = "cq-throw";
    private static final String STAYING_TAG = "cq_stay";

    /** The maps of every {@code framemap}. */
    private static final List<MapItemSavedData> FRAMED_MAPS = new ArrayList<>();

    private CqTestCommands() {}

    /** To call for each entity about to join a level. */
    public static void onEntityJoin(Entity entity) {
        if (entity instanceof ItemEntity item
                && THROWING_ITEM.equals(item.getItem().getHoverName().getString())) {
            throw new IllegalStateException("The test item " + THROWING_ITEM + " was dropped");
        }
    }

    /** Whether to cancel the entity's change of dimension. */
    public static boolean staysInDimension(Entity entity) {
        return CqLookup.tags(entity).contains(STAYING_TAG);
    }

    public static void register(
            CommandDispatcher<CommandSourceStack> dispatcher,
            Function<ServerLevel, ? extends ServerPlayer> fakePlayer) {
        dispatcher.register(Commands.literal("cqtest")
                .requires(CqOps::staff)
                .then(Commands.literal("id")
                        .then(idOf("entity", BuiltInRegistries.ENTITY_TYPE))
                        .then(idOf("item", BuiltInRegistries.ITEM))
                        .then(Commands.literal("block")
                                .then(Commands.argument("id", ResourceLocationArgument.id())
                                        .executes(CqTestCommands::blockStateId))))
                .then(Commands.literal("actionbar")
                        .then(Commands.argument("player", EntityArgument.player())
                                .then(Commands.argument("text", StringArgumentType.greedyString())
                                        .executes(CqTestCommands::actionBar))))
                .then(Commands.literal("items")
                        .then(Commands.argument("from", BlockPosArgument.blockPos())
                                .then(Commands.argument("to", BlockPosArgument.blockPos())
                                        .executes(CqTestCommands::items))))
                .then(Commands.literal("fakeplace")
                        .then(Commands.argument("pos", BlockPosArgument.blockPos())
                                .executes(context -> fakePlace(context, fakePlayer))))
                .then(Commands.literal("trader").executes(CqTestCommands::trader))
                .then(Commands.literal("framemap")
                        .then(Commands.argument("frame", EntityArgument.entity())
                                .executes(CqTestCommands::frameMap)))
                .then(Commands.literal("mapmarkers").executes(CqTestCommands::mapMarkers))
                .then(Commands.literal("raid")
                        .then(Commands.argument("pos", BlockPosArgument.blockPos())
                                .executes(CqTestCommands::raid)))
                .then(Commands.literal("blocktick")
                        .then(Commands.argument("pos", BlockPosArgument.blockPos())
                                .executes(CqTestCommands::blockTick)))
                .then(Commands.literal("randomticks")
                        .then(Commands.argument("pos", BlockPosArgument.blockPos())
                                .executes(CqTestCommands::randomTicks)))
                .then(Commands.literal("asfake")
                        .then(Commands.argument("command", StringArgumentType.greedyString())
                                .executes(context -> asFake(context, fakePlayer, false))))
                .then(Commands.literal("asfakeop")
                        .then(Commands.argument("command", StringArgumentType.greedyString())
                                .executes(context -> asFake(context, fakePlayer, true)))));
    }

    private static int asFake(
            CommandContext<CommandSourceStack> context,
            Function<ServerLevel, ? extends ServerPlayer> fakePlayer,
            boolean op) {
        CommandSourceStack source = context.getSource();
        ServerPlayer player = fakePlayer.apply(source.getLevel());
        PlayerList players = source.getServer().getPlayerList();
        String command = StringArgumentType.getString(context, "command");
        if (op) {
            CqOps.op(players, player);
        }
        try {
            CommandSourceStack fake = player.createCommandSourceStack().withSuppressedOutput();
            int result = source.getServer().getCommands().getDispatcher().execute(command, fake);
            return answer(context, "asfake " + result);
        } catch (CommandSyntaxException e) {
            return answer(context, "asfake refused");
        } finally {
            if (op) {
                CqOps.deop(players, player);
            }
        }
    }

    private static int frameMap(CommandContext<CommandSourceStack> context) throws CommandSyntaxException {
        if (!(EntityArgument.getEntity(context, "frame") instanceof ItemFrame frame)) {
            return answer(context, "framemap needs an item frame");
        }
        BlockPos pos = frame.blockPosition();
        ItemStack map = MapItem.create((ServerLevel) frame.level(), pos.getX(), pos.getZ(), (byte) 0, true, false);
        FRAMED_MAPS.add(MapItem.getSavedData(map, frame.level()));
        frame.setItem(map);
        return answer(context, "framemap set");
    }

    private static int mapMarkers(CommandContext<CommandSourceStack> context) {
        int count = 0;
        for (MapItemSavedData map : FRAMED_MAPS) {
            for (Object ignored : map.getDecorations()) {
                count++;
            }
        }
        return answer(context, "mapmarkers " + count);
    }

    private static int raid(CommandContext<CommandSourceStack> context) throws CommandSyntaxException {
        ServerLevel level = context.getSource().getLevel();
        BlockPos pos = BlockPosArgument.getLoadedBlockPos(context, "pos");
        CqRaid.later(level.getServer(), () -> {
            Pillager pillager = new Pillager(pillagerType(), level);
            pillager.setNoAi(true);
            CqRaid.join(level, pos, pillager);
        });
        return answer(context, "raid asked");
    }

    private static int blockTick(CommandContext<CommandSourceStack> context) throws CommandSyntaxException {
        ServerLevel level = context.getSource().getLevel();
        BlockPos pos = BlockPosArgument.getLoadedBlockPos(context, "pos");
        CqRaid.later(level.getServer(), () -> level.getBlockState(pos).tick(level, pos, level.getRandom()));
        return answer(context, "block tick asked");
    }

    private static int randomTicks(CommandContext<CommandSourceStack> context) throws CommandSyntaxException {
        ServerLevel level = context.getSource().getLevel();
        BlockPos pos = BlockPosArgument.getLoadedBlockPos(context, "pos");
        CqRaid.later(level.getServer(), () -> {
            BlockState state = level.getBlockState(pos);
            for (int i = 0; i < MAX_RANDOM_TICKS && level.getBlockState(pos) == state; i++) {
                state.randomTick(level, pos, level.getRandom());
            }
        });
        return answer(context, "random ticks asked");
    }

    @SuppressWarnings("unchecked")
    private static EntityType<Pillager> pillagerType() {
        return (EntityType<Pillager>)
                CqLookup.byId(BuiltInRegistries.ENTITY_TYPE, ResourceLocation.tryParse("minecraft:pillager"));
    }

    private static int trader(CommandContext<CommandSourceStack> context) {
        ServerLevel level = context.getSource().getServer().overworld();
        WanderingTraderSpawner spawner = CqTrader.spawner(level.getServer());
        try {
            Method spawn = spawnMethod();
            spawn.setAccessible(true);
            boolean spawned = false;
            for (int i = 0; i < 500 && !spawned; i++) {
                spawned = (boolean) spawn.invoke(spawner, level);
            }
            if (!spawned) {
                return answer(context, "trader not spawned");
            }
        } catch (ReflectiveOperationException e) {
            throw new IllegalStateException(e);
        }
        Entity trader = level.getEntities(EntityTypeTest.forClass(WanderingTrader.class), any -> true).stream()
                .findFirst()
                .orElse(null);
        if (trader == null) {
            return answer(context, "trader missing");
        }
        AABB around = trader.getBoundingBox().inflate(16);
        List<TraderLlama> llamas = level.getEntitiesOfClass(TraderLlama.class, around);
        long led = llamas.stream()
                .filter(llama -> llama.getLeashHolder() == trader)
                .count();
        int leads = level.getEntitiesOfClass(
                        ItemEntity.class, around, item -> item.getItem().is(Items.LEAD))
                .size();
        BlockPos at = trader.blockPosition();
        return answer(
                context,
                "trader at " + at.getX() + " " + at.getY() + " " + at.getZ() + " llamas " + llamas.size() + " led "
                        + led + " leads " + leads);
    }

    /** Found by its signature: its name is not the same at run time on every loader. */
    private static Method spawnMethod() {
        return Stream.of(WanderingTraderSpawner.class.getDeclaredMethods())
                .filter(method -> method.getReturnType() == boolean.class)
                .filter(method -> Arrays.equals(method.getParameterTypes(), new Class<?>[] {ServerLevel.class}))
                .findFirst()
                .orElseThrow(() -> new IllegalStateException("WanderingTraderSpawner has no spawn(ServerLevel)"));
    }

    private static int fakePlace(
            CommandContext<CommandSourceStack> context, Function<ServerLevel, ? extends ServerPlayer> fakePlayer)
            throws CommandSyntaxException {
        ServerLevel level = context.getSource().getLevel();
        BlockPos pos = BlockPosArgument.getLoadedBlockPos(context, "pos");
        ServerPlayer player = fakePlayer.apply(level);
        player.setItemInHand(InteractionHand.MAIN_HAND, new ItemStack(Items.HOPPER));
        BlockHitResult hit = new BlockHitResult(Vec3.atCenterOf(pos), Direction.UP, pos, false);
        InteractionResult result =
                player.getMainHandItem().useOn(new UseOnContext(player, InteractionHand.MAIN_HAND, hit));
        return answer(context, "fakeplace " + (result.consumesAction() ? "done" : result));
    }

    private static <T> LiteralArgumentBuilder<CommandSourceStack> idOf(String kind, Registry<T> registry) {
        return Commands.literal(kind)
                .then(Commands.argument("id", ResourceLocationArgument.id()).executes(context -> {
                    ResourceLocation id = ResourceLocationArgument.getId(context, "id");
                    if (!registry.containsKey(id)) {
                        return unknown(context, kind, id);
                    }
                    return answer(context, kind + " " + id + " " + registry.getId(CqLookup.byId(registry, id)));
                }));
    }

    private static int blockStateId(CommandContext<CommandSourceStack> context) {
        ResourceLocation id = ResourceLocationArgument.getId(context, "id");
        if (!BuiltInRegistries.BLOCK.containsKey(id)) {
            return unknown(context, "block", id);
        }
        Block block = CqLookup.byId(BuiltInRegistries.BLOCK, id);
        return answer(context, "block " + id + " " + Block.getId(block.defaultBlockState()));
    }

    private static int actionBar(CommandContext<CommandSourceStack> context) throws CommandSyntaxException {
        ServerPlayer player = EntityArgument.getPlayer(context, "player");
        player.sendSystemMessage(Component.literal(StringArgumentType.getString(context, "text")), true);
        return answer(context, "actionbar sent to " + player.getScoreboardName());
    }

    private static int items(CommandContext<CommandSourceStack> context) {
        AABB box = AABB.of(BoundingBox.fromCorners(
                BlockPosArgument.getBlockPos(context, "from"), BlockPosArgument.getBlockPos(context, "to")));
        Map<String, Integer> totals = new TreeMap<>();
        for (ItemEntity item : context.getSource().getLevel().getEntitiesOfClass(ItemEntity.class, box)) {
            ItemStack stack = item.getItem();
            totals.merge(BuiltInRegistries.ITEM.getKey(stack.getItem()).toString(), stack.getCount(), Integer::sum);
        }
        StringBuilder text = new StringBuilder("items");
        totals.forEach((id, count) -> text.append(' ').append(id).append('=').append(count));
        return answer(context, text.toString());
    }

    private static int answer(CommandContext<CommandSourceStack> context, String text) {
        context.getSource().sendSuccess(() -> Component.literal(text), false);
        return 1;
    }

    private static int unknown(CommandContext<CommandSourceStack> context, String kind, ResourceLocation id) {
        context.getSource().sendFailure(Component.literal("Unknown " + kind + " " + id));
        return 0;
    }
}
