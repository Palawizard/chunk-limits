package fr.palawi.chunklimits.mixin;

import fr.palawi.chunklimits.mc.HookTrace;
import fr.palawi.chunklimits.mc.LimitServer;
import net.minecraft.core.BlockPos;
import net.minecraft.server.level.ServerLevel;
import net.minecraft.world.level.block.state.BlockState;
import net.minecraft.world.level.chunk.LevelChunk;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfoReturnable;

/**
 * Block changes: {@code setBlockState} returns the old state only when the block really changed, on
 * every loader.
 */
@Mixin(LevelChunk.class)
abstract class LevelChunkBlocksMixin {
    @Inject(
            method =
                    "setBlockState(Lnet/minecraft/core/BlockPos;Lnet/minecraft/world/level/block/state/BlockState;Z)Lnet/minecraft/world/level/block/state/BlockState;",
            at = @At("RETURN"))
    private void chunklimits$blockChanged(
            BlockPos pos, BlockState state, boolean moved, CallbackInfoReturnable<BlockState> cir) {
        BlockState old = cir.getReturnValue();
        if (old == null) {
            return;
        }
        LevelChunk chunk = (LevelChunk) (Object) this;
        if (HookTrace.enabled() && chunk.getLevel() instanceof ServerLevel) {
            HookTrace.reached("block-change", old + " to " + state + " at " + pos.toShortString());
        }
        LimitServer.blockChanged(chunk, pos, old, state);
    }
}
