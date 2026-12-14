package fr.palawi.chunklimits.mixin;

import fr.palawi.chunklimits.mc.EntityAdds;
import net.minecraft.server.level.ServerLevel;
import net.minecraft.world.entity.npc.WanderingTraderSpawner;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfoReturnable;

/**
 * The spawner leashes two llamas to the trader it made even when the trader is not added: with a
 * refused trader, each llama would drop a lead it was never given.
 */
@Mixin(WanderingTraderSpawner.class)
abstract class WanderingTraderSpawnerMixin {
    @Inject(method = "spawn(Lnet/minecraft/server/level/ServerLevel;)Z", at = @At("HEAD"))
    private void chunklimits$enterSpawn(ServerLevel level, CallbackInfoReturnable<Boolean> cir) {
        EntityAdds.TRACKER.enterSpared();
    }

    @Inject(method = "spawn(Lnet/minecraft/server/level/ServerLevel;)Z", at = @At("RETURN"))
    private void chunklimits$exitSpawn(ServerLevel level, CallbackInfoReturnable<Boolean> cir) {
        EntityAdds.TRACKER.exitSpared();
    }
}
