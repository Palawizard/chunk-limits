package fr.palawi.chunklimits.mc;

import fr.palawi.chunklimits.mixin.LivingEntityInvoker;
import fr.palawi.chunklimits.mixin.MobEquipmentInvoker;
import fr.palawi.chunklimits.mixin.VehicleEntityInvoker;
import net.minecraft.server.level.ServerLevel;
import net.minecraft.world.SimpleContainer;
import net.minecraft.world.entity.Entity;
import net.minecraft.world.entity.EquipmentSlot;
import net.minecraft.world.entity.LivingEntity;
import net.minecraft.world.entity.Mob;
import net.minecraft.world.entity.boss.enderdragon.EnderDragon;
import net.minecraft.world.entity.boss.wither.WitherBoss;
import net.minecraft.world.entity.decoration.ArmorStand;
import net.minecraft.world.entity.decoration.BlockAttachedEntity;
import net.minecraft.world.entity.npc.InventoryCarrier;
import net.minecraft.world.entity.vehicle.MinecartTNT;
import net.minecraft.world.entity.vehicle.VehicleEntity;
import net.minecraft.world.item.ItemStack;
import net.minecraft.world.item.Items;
import net.minecraft.world.level.GameRules;

/**
 * Removes an entity with what it carries (REM-01): its inventory, its equipment with a guaranteed
 * drop, and itself as an item for vehicles and decorations; no loot table and no experience.
 * Drops follow {@code doEntityDrops}, except what a chest boat or a container minecart holds, which
 * the game always drops. Should a drop throw, the entity stays with what it has not dropped yet. One
 * copy per version.
 */
final class EntityDrops {
    private EntityDrops() {}

    /** The ender dragon and the wither: removing them would break the fight or its reward. */
    static boolean neverRemoved(Entity entity) {
        return entity instanceof EnderDragon || entity instanceof WitherBoss;
    }

    static void remove(Entity entity, ServerLevel level) {
        boolean drops = level.getGameRules().getBoolean(GameRules.RULE_DOENTITYDROPS);
        if (entity instanceof MinecartTNT minecart) {
            // destroy(DamageSource) would prime the TNT of a moving minecart; destroy(Item) only drops it.
            minecart.destroy(Items.TNT_MINECART);
        } else if (entity instanceof VehicleEntity vehicle) {
            // Removes the vehicle with its contents dropped, and drops it as an item under doEntityDrops.
            ((VehicleEntityInvoker) vehicle)
                    .chunklimits$destroy(level.damageSources().generic());
        } else if (entity instanceof BlockAttachedEntity attached) {
            // Item frames and paintings check doEntityDrops themselves.
            attached.dropItem(null);
            attached.discard();
        } else if (entity instanceof ArmorStand stand) {
            if (drops) {
                dropArmorStand(stand);
            }
            stand.discard();
        } else if (entity instanceof LivingEntity living) {
            if (drops) {
                dropCarried(living);
            }
            living.discard();
        } else {
            entity.discard();
        }
    }

    private static void dropArmorStand(ArmorStand stand) {
        for (EquipmentSlot slot : EquipmentSlot.values()) {
            ItemStack item = stand.getItemBySlot(slot);
            if (!item.isEmpty()) {
                stand.spawnAtLocation(item);
                stand.setItemSlot(slot, ItemStack.EMPTY);
            }
        }
        stand.spawnAtLocation(new ItemStack(Items.ARMOR_STAND));
    }

    /**
     * What the game drops for the mob outside its loot table: saddles, horse and allay inventories,
     * then the equipment it picked up or was given, then the inventory of villagers and piglins.
     */
    private static void dropCarried(LivingEntity living) {
        ((LivingEntityInvoker) living).chunklimits$dropEquipment();
        if (living instanceof Mob mob) {
            dropPreservedEquipment(mob);
        }
        if (living instanceof InventoryCarrier carrier) {
            SimpleContainer inventory = carrier.getInventory();
            for (int slot = 0; slot < inventory.getContainerSize(); slot++) {
                living.spawnAtLocation(inventory.getItem(slot));
                inventory.setItem(slot, ItemStack.EMPTY);
            }
        }
    }

    /** The equipment whose drop is guaranteed: a drop chance over 1. */
    private static void dropPreservedEquipment(Mob mob) {
        for (EquipmentSlot slot : EquipmentSlot.values()) {
            ItemStack item = mob.getItemBySlot(slot);
            if (!item.isEmpty() && ((MobEquipmentInvoker) mob).chunklimits$equipmentDropChance(slot) > 1.0f) {
                mob.spawnAtLocation(item);
                mob.setItemSlot(slot, ItemStack.EMPTY);
            }
        }
    }
}
