package fr.palawi.chunklimits.mixin;

import fr.palawi.chunklimits.mc.EntityAdds;
import net.minecraft.world.level.block.DriedGhastBlock;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfo;

/**
 * A dried ghast block becomes a ghastling: the block is removed first.
 */
@Mixin(DriedGhastBlock.class)
abstract class DriedGhastBlockMixin {
    @Inject(method = "spawnGhastling", at = @At("HEAD"))
    private void chunklimits$enterSpawn(CallbackInfo ci) {
        EntityAdds.TRACKER.enterSpared();
    }

    @Inject(method = "spawnGhastling", at = @At("RETURN"))
    private void chunklimits$exitSpawn(CallbackInfo ci) {
        EntityAdds.TRACKER.exitSpared();
    }
}
