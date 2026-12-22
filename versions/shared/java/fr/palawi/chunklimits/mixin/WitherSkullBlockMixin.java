package fr.palawi.chunklimits.mixin;

import fr.palawi.chunklimits.mc.EntityAdds;
import net.minecraft.core.BlockPos;
import net.minecraft.world.level.Level;
import net.minecraft.world.level.block.WitherSkullBlock;
import net.minecraft.world.level.block.entity.SkullBlockEntity;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfo;

/** A built wither: its blocks are used up. */
@Mixin(WitherSkullBlock.class)
abstract class WitherSkullBlockMixin {
    @Inject(
            method = "checkSpawn(Lnet/minecraft/world/level/Level;Lnet/minecraft/core/BlockPos;"
                    + "Lnet/minecraft/world/level/block/entity/SkullBlockEntity;)V",
            at = @At("HEAD"))
    private static void chunklimits$enterWither(Level level, BlockPos pos, SkullBlockEntity skull, CallbackInfo ci) {
        if (!level.isClientSide()) {
            EntityAdds.TRACKER.enterSpared();
        }
    }

    @Inject(
            method = "checkSpawn(Lnet/minecraft/world/level/Level;Lnet/minecraft/core/BlockPos;"
                    + "Lnet/minecraft/world/level/block/entity/SkullBlockEntity;)V",
            at = @At("RETURN"))
    private static void chunklimits$exitWither(Level level, BlockPos pos, SkullBlockEntity skull, CallbackInfo ci) {
        if (!level.isClientSide()) {
            EntityAdds.TRACKER.exitSpared();
        }
    }
}
