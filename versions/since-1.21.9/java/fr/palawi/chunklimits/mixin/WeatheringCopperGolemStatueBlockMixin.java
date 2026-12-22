package fr.palawi.chunklimits.mixin;

import fr.palawi.chunklimits.mc.EntityAdds;
import net.minecraft.core.BlockPos;
import net.minecraft.world.InteractionHand;
import net.minecraft.world.InteractionResult;
import net.minecraft.world.entity.player.Player;
import net.minecraft.world.item.ItemStack;
import net.minecraft.world.level.Level;
import net.minecraft.world.level.block.WeatheringCopperGolemStatueBlock;
import net.minecraft.world.level.block.state.BlockState;
import net.minecraft.world.phys.BlockHitResult;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfoReturnable;

/**
 * An axe turns a statue back into its copper golem: the statue is removed anyway.
 */
@Mixin(WeatheringCopperGolemStatueBlock.class)
abstract class WeatheringCopperGolemStatueBlockMixin {
    @Inject(method = "useItemOn", at = @At("HEAD"))
    private void chunklimits$enterUse(
            ItemStack stack,
            BlockState state,
            Level level,
            BlockPos pos,
            Player player,
            InteractionHand hand,
            BlockHitResult hit,
            CallbackInfoReturnable<InteractionResult> cir) {
        if (!level.isClientSide()) {
            EntityAdds.TRACKER.enterSpared();
        }
    }

    @Inject(method = "useItemOn", at = @At("RETURN"))
    private void chunklimits$exitUse(
            ItemStack stack,
            BlockState state,
            Level level,
            BlockPos pos,
            Player player,
            InteractionHand hand,
            BlockHitResult hit,
            CallbackInfoReturnable<InteractionResult> cir) {
        if (!level.isClientSide()) {
            EntityAdds.TRACKER.exitSpared();
        }
    }
}
