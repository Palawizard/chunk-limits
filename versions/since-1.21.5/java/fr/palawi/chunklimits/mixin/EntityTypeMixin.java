package fr.palawi.chunklimits.mixin;

import fr.palawi.chunklimits.mc.SpawnEggRefund;
import net.minecraft.core.BlockPos;
import net.minecraft.server.level.ServerLevel;
import net.minecraft.world.entity.Entity;
import net.minecraft.world.entity.EntitySpawnReason;
import net.minecraft.world.entity.EntityType;
import net.minecraft.world.entity.LivingEntity;
import net.minecraft.world.item.ItemStack;
import net.minecraft.world.item.SpawnEggItem;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfoReturnable;

/** A spawn egg in a dispenser is given back when its mob is refused: the dispenser uses it up after. */
@Mixin(EntityType.class)
abstract class EntityTypeMixin {
    @Inject(
            method = "spawn(Lnet/minecraft/server/level/ServerLevel;Lnet/minecraft/world/item/ItemStack;"
                    + "Lnet/minecraft/world/entity/LivingEntity;Lnet/minecraft/core/BlockPos;"
                    + "Lnet/minecraft/world/entity/EntitySpawnReason;ZZ)Lnet/minecraft/world/entity/Entity;",
            at = @At("HEAD"))
    private void chunklimits$enterItemSpawn(
            ServerLevel level,
            ItemStack stack,
            LivingEntity user,
            BlockPos pos,
            EntitySpawnReason reason,
            boolean alignPosition,
            boolean invertY,
            CallbackInfoReturnable<Entity> cir) {
        if (reason == EntitySpawnReason.DISPENSER && stack != null && stack.getItem() instanceof SpawnEggItem) {
            SpawnEggRefund.start(stack);
        }
    }

    @Inject(
            method = "spawn(Lnet/minecraft/server/level/ServerLevel;Lnet/minecraft/world/item/ItemStack;"
                    + "Lnet/minecraft/world/entity/LivingEntity;Lnet/minecraft/core/BlockPos;"
                    + "Lnet/minecraft/world/entity/EntitySpawnReason;ZZ)Lnet/minecraft/world/entity/Entity;",
            at = @At("RETURN"))
    private void chunklimits$exitItemSpawn(
            ServerLevel level,
            ItemStack stack,
            LivingEntity user,
            BlockPos pos,
            EntitySpawnReason reason,
            boolean alignPosition,
            boolean invertY,
            CallbackInfoReturnable<Entity> cir) {
        if (reason == EntitySpawnReason.DISPENSER && stack != null && stack.getItem() instanceof SpawnEggItem) {
            SpawnEggRefund.endBeforeUse();
        }
    }
}
