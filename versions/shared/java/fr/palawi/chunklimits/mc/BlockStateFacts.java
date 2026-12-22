package fr.palawi.chunklimits.mc;

import fr.palawi.chunklimits.core.rules.TargetFacts;
import net.minecraft.core.registries.BuiltInRegistries;
import net.minecraft.core.registries.Registries;
import net.minecraft.tags.TagKey;
import net.minecraft.world.level.block.Block;
import net.minecraft.world.level.block.state.BlockState;

/** What the game knows about a block state, for block rules (RULE-01). */
final class BlockStateFacts implements TargetFacts<BlockState> {
    static final BlockStateFacts INSTANCE = new BlockStateFacts();

    private BlockStateFacts() {}

    @Override
    public String id(BlockState state) {
        return BuiltInRegistries.BLOCK.getKey(state.getBlock()).toString();
    }

    @Override
    public boolean hasTag(BlockState state, String tag) {
        TagKey<Block> key = TagKey.create(Registries.BLOCK, Ids.of(tag));
        return state.is(key);
    }

    @Override
    public boolean inGroup(BlockState state, String group) {
        return group.equals("block_entities") && state.hasBlockEntity();
    }

    @Override
    public boolean knownId(String id) {
        return BuiltInRegistries.BLOCK.containsKey(Ids.of(id));
    }

    @Override
    public boolean knownTag(String tag) {
        return Ids.knownTag(BuiltInRegistries.BLOCK, TagKey.create(Registries.BLOCK, Ids.of(tag)));
    }
}
