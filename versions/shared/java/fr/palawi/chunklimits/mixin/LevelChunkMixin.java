package fr.palawi.chunklimits.mixin;

import fr.palawi.chunklimits.mc.HookTrace;
import fr.palawi.chunklimits.mc.LimitServer;
import net.minecraft.server.level.ServerLevel;
import net.minecraft.world.level.chunk.LevelChunk;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfo;

/**
 * Chunk load and unload: {@code setLoaded} turns true once the chunk is full (its blocks final) and
 * false when it unloads, both on the server thread.
 */
@Mixin(LevelChunk.class)
abstract class LevelChunkMixin {
    @Inject(method = "setLoaded", at = @At("TAIL"))
    private void chunklimits$loadedChanged(boolean loaded, CallbackInfo ci) {
        LevelChunk chunk = (LevelChunk) (Object) this;
        if (HookTrace.enabled() && chunk.getLevel() instanceof ServerLevel) {
            HookTrace.reached(
                    loaded ? "chunk-load" : "chunk-unload", chunk.getPos().toString());
        }
        if (loaded) {
            LimitServer.chunkLoaded(chunk);
        } else {
            LimitServer.chunkUnloaded(chunk);
        }
    }
}
