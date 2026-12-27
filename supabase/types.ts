/* eslint-disable */
// AUTO-GENERATED — DO NOT EDIT
// Run migrations to regenerate.

export type Json =
  | string
  | number
  | boolean
  | null
  | { [key: string]: Json | undefined }
  | Json[]

export type Database = {
  // Allows to automatically instantiate createClient with right options
  // instead of createClient<Database, { PostgrestVersion: 'XX' }>(URL, KEY)
  __InternalSupabase: {
    PostgrestVersion: "17.2"
  }
  public: {
    Tables: {
      medicines: {
        Row: {
          category: string
          dosage: string
          form: string
          id: string
          name: string
          needs_prescription: boolean
        }
        ComputedFields: never
        Insert: {
          category: string
          dosage: string
          form: string
          id: string
          name: string
          needs_prescription?: boolean
        }
        Update: {
          category?: string
          dosage?: string
          form?: string
          id?: string
          name?: string
          needs_prescription?: boolean
        }
        Relationships: []
      }
      messages: {
        Row: {
          created_at: string
          from_pharmacy: boolean
          id: string
          kind: string
          pharmacy_id: string
          prescription_path: string | null
          text: string
          user_id: string
        }
        ComputedFields: never
        Insert: {
          created_at?: string
          from_pharmacy?: boolean
          id?: string
          kind?: string
          pharmacy_id: string
          prescription_path?: string | null
          text: string
          user_id?: string
        }
        Update: {
          created_at?: string
          from_pharmacy?: boolean
          id?: string
          kind?: string
          pharmacy_id?: string
          prescription_path?: string | null
          text?: string
          user_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "messages_pharmacy_id_fkey"
            columns: ["pharmacy_id"]
            isOneToOne: false
            referencedRelation: "pharmacies"
            referencedColumns: ["id"]
          },
        ]
      }
      offers: {
        Row: {
          available: boolean
          medicine_id: string
          pharmacy_id: string
          price: number
          updated_at: string
        }
        ComputedFields: never
        Insert: {
          available?: boolean
          medicine_id: string
          pharmacy_id: string
          price: number
          updated_at?: string
        }
        Update: {
          available?: boolean
          medicine_id?: string
          pharmacy_id?: string
          price?: number
          updated_at?: string
        }
        Relationships: [
          {
            foreignKeyName: "offers_medicine_id_fkey"
            columns: ["medicine_id"]
            isOneToOne: false
            referencedRelation: "medicines"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "offers_pharmacy_id_fkey"
            columns: ["pharmacy_id"]
            isOneToOne: false
            referencedRelation: "pharmacies"
            referencedColumns: ["id"]
          },
        ]
      }
      orders: {
        Row: {
          created_at: string
          delivery_code: string
          delivery_fee: number
          id: string
          latitude: number
          longitude: number
          medicine_id: string
          note: string
          payment: string
          pharmacy_id: string
          prescription_path: string | null
          price: number
          status: string
          user_id: string
        }
        ComputedFields: never
        Insert: {
          created_at?: string
          delivery_code?: string
          delivery_fee?: number
          id?: string
          latitude: number
          longitude: number
          medicine_id: string
          note?: string
          payment: string
          pharmacy_id: string
          prescription_path?: string | null
          price?: number
          status?: string
          user_id?: string
        }
        Update: {
          created_at?: string
          delivery_code?: string
          delivery_fee?: number
          id?: string
          latitude?: number
          longitude?: number
          medicine_id?: string
          note?: string
          payment?: string
          pharmacy_id?: string
          prescription_path?: string | null
          price?: number
          status?: string
          user_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "orders_medicine_id_fkey"
            columns: ["medicine_id"]
            isOneToOne: false
            referencedRelation: "medicines"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "orders_pharmacy_id_fkey"
            columns: ["pharmacy_id"]
            isOneToOne: false
            referencedRelation: "pharmacies"
            referencedColumns: ["id"]
          },
        ]
      }
      pharmacies: {
        Row: {
          address: string
          closes_at: number
          id: string
          is_example: boolean
          latitude: number
          longitude: number
          name: string
          offers_delivery: boolean
          on_duty: boolean
          opens_at: number
          phone: string
        }
        ComputedFields: never
        Insert: {
          address: string
          closes_at: number
          id: string
          is_example?: boolean
          latitude: number
          longitude: number
          name: string
          offers_delivery?: boolean
          on_duty?: boolean
          opens_at: number
          phone: string
        }
        Update: {
          address?: string
          closes_at?: number
          id?: string
          is_example?: boolean
          latitude?: number
          longitude?: number
          name?: string
          offers_delivery?: boolean
          on_duty?: boolean
          opens_at?: number
          phone?: string
        }
        Relationships: []
      }
      tips: {
        Row: {
          icon: string
          id: string
          text: string
          title: string
        }
        ComputedFields: never
        Insert: {
          icon: string
          id: string
          text: string
          title: string
        }
        Update: {
          icon?: string
          id?: string
          text?: string
          title?: string
        }
        Relationships: []
      }
    }
    Views: {
      [_ in never]: never
    }
    Functions: {
      delete_account: { Args: Record<PropertyKey, never>; Returns: undefined }
    }
    Enums: {
      [_ in never]: never
    }
    CompositeTypes: {
      [_ in never]: never
    }
  }
}

type DatabaseWithoutInternals = Omit<Database, "__InternalSupabase">

type DefaultSchema = DatabaseWithoutInternals[Extract<keyof Database, "public">]

export type Tables<
  DefaultSchemaTableNameOrOptions extends
    | keyof (DefaultSchema["Tables"] & DefaultSchema["Views"])
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends (DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof (DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"] &
        DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Views"])
    : never) = never,
> = DefaultSchemaTableNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? (DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"] &
      DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Views"])[TableName] extends {
      Row: infer R
    }
    ? R
    : never
  : DefaultSchemaTableNameOrOptions extends keyof (DefaultSchema["Tables"] &
        DefaultSchema["Views"])
    ? (DefaultSchema["Tables"] &
        DefaultSchema["Views"])[DefaultSchemaTableNameOrOptions] extends {
        Row: infer R
      }
      ? R
      : never
    : never

export type TablesInsert<
  DefaultSchemaTableNameOrOptions extends
    | keyof DefaultSchema["Tables"]
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends (DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"]
    : never) = never,
> = DefaultSchemaTableNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"][TableName] extends {
      Insert: infer I
    }
    ? I
    : never
  : DefaultSchemaTableNameOrOptions extends keyof DefaultSchema["Tables"]
    ? DefaultSchema["Tables"][DefaultSchemaTableNameOrOptions] extends {
        Insert: infer I
      }
      ? I
      : never
    : never

export type TablesUpdate<
  DefaultSchemaTableNameOrOptions extends
    | keyof DefaultSchema["Tables"]
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends (DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"]
    : never) = never,
> = DefaultSchemaTableNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"][TableName] extends {
      Update: infer U
    }
    ? U
    : never
  : DefaultSchemaTableNameOrOptions extends keyof DefaultSchema["Tables"]
    ? DefaultSchema["Tables"][DefaultSchemaTableNameOrOptions] extends {
        Update: infer U
      }
      ? U
      : never
    : never

export type Enums<
  DefaultSchemaEnumNameOrOptions extends
    | keyof DefaultSchema["Enums"]
    | { schema: keyof DatabaseWithoutInternals },
  EnumName extends (DefaultSchemaEnumNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaEnumNameOrOptions["schema"]]["Enums"]
    : never) = never,
> = DefaultSchemaEnumNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[DefaultSchemaEnumNameOrOptions["schema"]]["Enums"][EnumName]
  : DefaultSchemaEnumNameOrOptions extends keyof DefaultSchema["Enums"]
    ? DefaultSchema["Enums"][DefaultSchemaEnumNameOrOptions]
    : never

export type CompositeTypes<
  PublicCompositeTypeNameOrOptions extends
    | keyof DefaultSchema["CompositeTypes"]
    | { schema: keyof DatabaseWithoutInternals },
  CompositeTypeName extends (PublicCompositeTypeNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[PublicCompositeTypeNameOrOptions["schema"]]["CompositeTypes"]
    : never) = never,
> = PublicCompositeTypeNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[PublicCompositeTypeNameOrOptions["schema"]]["CompositeTypes"][CompositeTypeName]
  : PublicCompositeTypeNameOrOptions extends keyof DefaultSchema["CompositeTypes"]
    ? DefaultSchema["CompositeTypes"][PublicCompositeTypeNameOrOptions]
    : never

export const Constants = {
  public: {
    Enums: {},
  },
} as const
